FROM python:3.13-slim
WORKDIR /work
COPY performance/ /work/performance/
RUN pip install --no-cache-dir locust==2.48.0
ENV PYTHONPATH=/work
ENTRYPOINT ["python", "-m", "locust"]
