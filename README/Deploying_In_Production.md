# Deploying TextCritical in Production

## Change the secret key

You will need to change the *SECRET_KEY* in the settings file needs to be unique. The Docker container will automatically generate it on startup and store it in ```/db/secret.txt``` if you don't define one.

## Setting the detault site

You will need to set the default site to match your domain name. Open the administration UI and navigate to the defaul site to change the domain name accordingly.

## Adding social authentication

Social authentication will allow others to store state in TextCritical.net. Follow the below directions to set this up:

1. Create auth provider [in Google](https://django-allauth.readthedocs.io/en/latest/providers.html#google). You may need to make a new project. Note that the client should be under “OAuth 2.0 Client IDs”.
2. Create a [new social app](http://localhost:8080/admin/socialaccount/socialapp/add/) in TextCritical's admin UI.
3. Publish app in Google to make it accessible to the public.

## Updating containers to a newer version

New releases are published to Docker Hub as `lukemurphey/textcritical` (tagged `latest` and with the version number, e.g. `5.0.9`). Your database, search indexes, and secret key live in the mounted volumes (`/db` and `/usr/src/app/var`), so they are kept when the container is replaced.

It is a good idea to back up the mounted `db` directory before updating.

### Using Docker Compose

From the directory containing your `docker-compose.yml`:

```bash
docker compose pull
docker compose up -d
```

This downloads the newer image and recreates the container only if the image changed. Make sure the `image:` in your compose file points to `lukemurphey/textcritical:latest` (or a specific version tag) rather than a locally built image.

### Using plain Docker

```bash
docker pull lukemurphey/textcritical:latest
docker stop textcritical
docker rm textcritical
docker run --name textcritical -d -p 8080:8080/tcp \
    -v /path/to/var:/db \
    -v /path/to/var:/usr/src/app/var \
    lukemurphey/textcritical:latest
```

Use the same volume paths and options you used when you first created the container.

### Pinning or rolling back

To run a specific version, replace `latest` with the version tag (e.g. `lukemurphey/textcritical:5.0.8`). To roll back, change the tag to the previous version and repeat the steps above.

### Cleaning up

Old images are left on disk after an update. Remove unused ones with:

```bash
docker image prune
```
