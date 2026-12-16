FROM python:3.13-alpine
WORKDIR /app
COPY server.py seed.json ./
COPY public ./public
# the database lives in the /data volume; server.py opens /app/budget.db
RUN ln -s /data/budget.db /app/budget.db && mkdir -p /data
EXPOSE 8000
CMD ["python3", "-u", "server.py", "--host", "0.0.0.0", "--port", "8000"]
