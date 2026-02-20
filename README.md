# DB LAB 1
![er-diagram](./er_diagram.png)
1. `docker build -t sales-db .`
2. `docker run --name pg -d sales-db`
3. `docker exec -i -t pg bash`
### Back up
4. `pg_dump -U app -d sales_db -f /tmp/sales_db.dump`
5. `psql -U app -d postgres`
6. `DROP DATABASE sales_db`
7. `createdb -U app sales_db`
8. `psql -U app -f /tmp/sales_db.dump`

# from your project folder (WSL)
docker compose exec -T db psql -U app -d sales_db -v ON_ERROR_STOP=1 < lab2.sql


