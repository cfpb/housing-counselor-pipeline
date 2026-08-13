#!/usr/bin/env bash

set -euo pipefail

IMAGE="${IMAGE:?IMAGE must be set}"
BUCKET=hud-test
MOTO_PORT=5000

cleanup() { docker rm -f moto >/dev/null 2>&1 || true; }
trap cleanup EXIT

# Test wkhtmltopdf HTML to PDF conversion.
echo "Testing wkhtmltopdf"
docker run --rm "$IMAGE" sh -eu -c '
  echo "<html><body><h1>Hello</h1></body></html>" > /tmp/test.html
  wkhtmltopdf /tmp/test.html /tmp/test.pdf
  head -c 4 /tmp/test.pdf | grep -q "%PDF"
'

# Simulate an S3 bucket using moto. PUTting to the bucket creates it.
echo "Simulating S3 bucket using moto"
docker run -d --rm --name moto -p "${MOTO_PORT}:5000" motoserver/moto:5.2.2 >/dev/null

for _ in $(seq 30); do
  curl -fsS -o /dev/null "http://localhost:${MOTO_PORT}/moto-api/" && break
  sleep 1
done

curl -fsS -X PUT "http://localhost:${MOTO_PORT}/${BUCKET}" >/dev/null

# Test s4cmd against our simulated S3 bucket.
echo "Testing s4cmd against simulated S3"
docker run --rm --network host \
  -e AWS_DEFAULT_REGION=us-east-1 \
  -e S3_ACCESS_KEY=test -e S3_SECRET_KEY=test \
  "$IMAGE" sh -eu -c "
    endpoint=http://localhost:${MOTO_PORT}
    echo 'test' > /tmp/upload.txt
    s4cmd --endpoint-url \$endpoint put -f /tmp/upload.txt s3://${BUCKET}/upload.txt
    s4cmd --endpoint-url \$endpoint ls s3://${BUCKET}/ | grep upload.txt
    s4cmd --endpoint-url \$endpoint get -f s3://${BUCKET}/upload.txt /tmp/download.txt
    diff /tmp/upload.txt /tmp/download.txt
  "
