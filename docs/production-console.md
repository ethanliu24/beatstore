# Open the production Rails console

## 1. Connect to the server

SSH into the VPS as per [Deployment Guide](deployment.md)

## 2. Find the running web container

Once you're connected, run:

```sh
docker ps --filter name=beatstore-web --format 'table {{.ID}}\t{{.Names}}\t{{.Status}}'
```

Copy the container ID from the first column. If you see multiple containers, check with the person deploying so you use the active one.

## 3. Open Rails console

Replace `CONTAINER_ID` with the ID you copied:

```sh
docker exec -it CONTAINER_ID bin/rails console
```

Run `Rails.env` in the console. It should return `"production"`. The console uses live data, so stick to read-only queries while debugging.

Type `exit` to return to the VPS shell.

## 4. Browse the source inside the container

From the VPS shell, use the same container ID to open a shell inside the container.

```sh
docker exec -it CONTAINER_ID bash
```

The deployed source is in `/rails`. Try these commands to list files and read the routes:

```sh
cd /rails
ls
ls app/controllers
cat config/routes.rb
```

Type `exit` to return to the VPS shell. Type `exit` again when you're ready to disconnect.

To run a single command from the VPS without opening a container shell, use `docker exec CONTAINER_ID ls /rails/app`.
