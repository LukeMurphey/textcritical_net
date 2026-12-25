# Setting up a new instance

These instructions will assume you are using Docker to run TextCritical because it is the easiest way to run the app.

## Configuring the databases

TextCritical is setup to support two databases:

1. Library: the library of works (Greek and English)
2. TextCritical: everything else (authentication, etc.)

For development, you can use SQLite for both of them.

### Setting up the library database

For development, you can use [this sample database](https://lukemurphey.net/attachments/download/461/library.sqlite). To use it, place it in `/var/db` (i.e. `var/db/library.sqlite`).

### Setting up the textcritical database

Start the Docker container:

    docker-compose up

Once the container comes up, connect to the container via shell and run the following command:

    python manage.py migrate

This will cause the textcritical to be initialized for you.

Now make the superuser account:

    python manage.py createsuperuser

This will make the superuser account such that you can log in; to do so, go to the http://localhost:8080/admin and log into the administration UI.

## Deploying in production

There are several more things you may wont to do for deploying the app in production. See [Deploying_In_Production.md](Deploying_In_Production.md) for details.

## Running locally without Docker (virtualenv)

These steps run the app directly from a Python virtualenv in `.venv` at the repo root instead of Docker.

### Create the virtualenv

From the repository root, create a virtualenv in `.venv` and install the Python dependencies:

    python3 -m venv .venv
    .venv/bin/pip install -r src/requirements.txt

If you use [uv](https://docs.astral.sh/uv/), this works too:

    uv venv .venv
    uv pip install --python .venv/bin/python -r src/requirements.txt

`.venv/` is listed in `.gitignore`, so it won't be committed.

To activate it in your shell (so `python` and `pip` refer to the virtualenv):

    source .venv/bin/activate

Run `deactivate` to leave it. The rest of these steps use `.venv/bin/python` explicitly, so activation is optional.

### Set up the databases

Place the library database at `var/library.sqlite` (see [Setting up the library database](#setting-up-the-library-database)), then from `src/` initialize the app database and create an admin account:

    ../.venv/bin/python manage.py migrate
    ../.venv/bin/python manage.py createsuperuser

This creates `var/text_critical.sqlite`, which holds user accounts. Logins come from this file, so an account made in another checkout (or in Docker) won't work here unless you copy that database over.

### Create the log directory

The logging configuration writes to `var/log/`, which isn't created automatically. Create it before starting the app:

    mkdir -p var/log

### Check `MEDIA_ROOT` in your local settings

`src/textcritical/settings.py` is not tracked by git. Make sure `MEDIA_ROOT` points at this checkout's `src/media/` directory; otherwise every `/media/...` URL will return 404.

### Build the front-end

The UI (`/media/dist/app.bundle.js`, `/media/dist/semantic.cosmo.css`, etc.) comes from the [textcritical_spa](https://github.com/LukeMurphey/textcritical_spa) submodule and must be built and copied into `src/media/dist`:

    git submodule update --init
    cd submodules/textcritical_spa
    yarn install --frozen-lockfile
    yarn run build
    cd ../..
    mkdir -p src/media/dist
    cp -r submodules/textcritical_spa/dist/. src/media/dist/
    cp -r submodules/textcritical_spa/public/. src/media/dist/

The copy steps mirror the `update_js` target in `build.xml` (`ant update_js` does the same thing if you have Ant installed). Rebuild and copy again whenever the submodule changes.

#### Node version

The development Docker images (`dockerfiles/development_env/Dockerfile` and `.devcontainer/Dockerfile`) install Node 22 LTS from NodeSource. Use Node 22 for local builds as well so they match.

Then start the server from `src/`:

    ../.venv/bin/python manage.py runserver
