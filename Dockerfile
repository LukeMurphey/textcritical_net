# This Docker image provides a way to run TextCritical.net within a container.
# Below are some details about how it works:
#    * This container will copy in the contents of ./src
#    * The Django settings file is deployed from src/textcritical/docker_image_settings.py
#    * The databases will need to be deployed locally:
#          * db/library.sqlite
#          * db/textcritical.sqlite
#
# To use this, first build the container:
#
#       docker build -t textcritical .
#
# Next, run the server (on port 8080):
#
#       docker run -p 8080:8080 textcritical
#
# You will likely want to map the database files:
#
#       docker run -p 8080:8080/tcp -v /opt/textcritical/db:/db /textcritical
#
# If you need to operate the shell, do it this way:
# 
#       docker run -it --entrypoint /bin/bash textcritical
#
# You can see the app logs using the following command:
#
#       tail /usr/src/app/var/log/app.log
#
# If you run into an issue of not having space, consider pruning. Something like this:
#
#       docker system prune

# See https://hub.docker.com/_/python
# Django/Python matrix is here: https://docs.djangoproject.com/en/3.0/faq/install/#what-python-version-can-i-use-with-django
FROM python:3.12-slim

# These are copied from python:2-onbuild (https://github.com/tomologic/docker-python/blob/master/2-onbuild/Dockerfile)
RUN mkdir -p /usr/src/app
WORKDIR /usr/src/app

COPY src/requirements.txt /usr/src/app/
RUN  apt-get update && \
             pip install --no-cache-dir -r requirements.txt && \
             apt-get install -y imagemagick --no-install-recommends && \
             apt-get clean && \
             rm -rf /var/lib/apt/lists/*

# Install Calibre (used to convert EPUB files to MOBI)
# Notes:
#    * pipefail makes the build fail if the download fails; otherwise "wget | sh" succeeds even when wget is missing
#    * python:3.12-slim doesn't include wget or xz-utils, which the installer needs
#    * ebook-convert loads Qt, which needs the EGL/OpenGL/X libraries below even when run headless
#    * The isolated install avoids the desktop integration (which needs xdg-utils); ebook-convert is linked into /usr/bin
#      to match EBOOK_CONVERT in docker_image_settings.py
#    * Parts of Calibre that EPUB to MOBI conversion doesn't use are removed to keep the image small: the installer's
#      download cache, the LanguageTool grammar checker, Qt translations and the ONNX runtime (used for text-to-speech)
#    * The Qt WebEngine (Chromium), Qt Quick/QML, Qt Multimedia, FFmpeg and text-to-speech libraries are also removed
#      (~290 MB); they're used by the Calibre GUI, viewer and PDF output, not by EPUB to MOBI conversion
#    * Only the EGL/OpenGL loaders are installed (not libgl1/libglx0, which pull in ~200 MB of Mesa drivers); the
#      offscreen Qt platform doesn't need hardware rendering
#    * The build converts a small test file (after the cleanup) so that a missing file or library fails the build
#      instead of the first MOBI download
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ENV QT_QPA_PLATFORM=offscreen
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        wget ca-certificates xz-utils \
        libegl1 libgl1 libglx0 libopengl0 libxkbcommon0 libxcb-cursor0 libfontconfig1 libfreetype6 libnss3 && \
    wget -nv -O- https://download.calibre-ebook.com/linux-installer.sh | sh /dev/stdin install_dir=/opt isolated=y && \
    ln -sf /opt/calibre/ebook-convert /usr/bin/ebook-convert && \
    rm -rf /tmp/calibre-installer-cache \
           /opt/calibre/resources/langtool \
           /opt/calibre/translations \
           /opt/calibre/lib/libonnxruntime.so* && \
    cd /opt/calibre && \
    rm -rf lib/libQt6WebEngine* lib/libQt6WebChannel* lib/libQt6Quick* lib/libQt6Qml* \
           lib/libQt6Multimedia* lib/libQt6SpatialAudio* lib/libQt6TextToSpeech* lib/libQt6Positioning* lib/libQt6Sensors* \
           lib/libavcodec* lib/libavformat* lib/libavutil* lib/libavfilter* lib/libavdevice* lib/libswscale* lib/libswresample* \
           lib/libespeak* lib/libpiper* share/espeak-ng-data \
           libexec/QtWebEngineProcess resources/qtwebengine* resources/icudtl.dat resources/v8_context_snapshot.bin \
           lib/calibre-extensions/PyQt6/QtWebEngine* lib/calibre-extensions/PyQt6/QtMultimedia* \
           lib/calibre-extensions/PyQt6/QtQuick* lib/calibre-extensions/PyQt6/QtQml* lib/calibre-extensions/PyQt6/QtTextToSpeech* && \
    cd / && \
    ebook-convert --version && \
    printf '<html><head><title>Test</title></head><body><p>Test</p></body></html>' > /tmp/calibre-test.html && \
    ebook-convert /tmp/calibre-test.html /tmp/calibre-test.mobi > /dev/null && \
    test -s /tmp/calibre-test.mobi && \
    rm -rf /tmp/calibre-test.* /root/.config/calibre && \
    apt-get purge -y wget xz-utils && apt-get autoremove -y && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

# Now copy in the textcritical files
RUN mkdir -p /usr/src/app/ && \
    mkdir -p /usr/src/app/var/ && \
    mkdir -p /db
COPY src /usr/src/app

# Copy over the Docker settings file
COPY src/textcritical/docker_image_settings.py /usr/src/app/textcritical/settings.py

# Create the necessary directories
RUN mkdir -p /usr/src/app/var/log/ && \
    mkdir -p /usr/src/app/var/indexes && \
    mkdir -p /usr/src/app/media/files/ && \
    mkdir -p /usr/src/app/var/cache


# Collect the static files
RUN python /usr/src/app/manage.py collectstatic --noinput

# Create a default admin user
#RUN python /usr/src/app/manage.py migrate
#RUN echo "from django.contrib.auth.models import User; User.objects.create_superuser('admin', 'admin@example.com', 'changeme')" | python /usr/src/app/manage.py shell

# EXPOSE port 8080 to allow communication to/from the Django server
EXPOSE 8080

# Start the server
ENTRYPOINT ["/usr/src/app/run_server_docker.sh"]
