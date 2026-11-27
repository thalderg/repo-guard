# repo-guard-scan: clones and reads a repository. Runs nothing from it.
FROM python:3.12-alpine
RUN apk add --no-cache git && adduser -D -u 10001 rg
USER rg
WORKDIR /work
