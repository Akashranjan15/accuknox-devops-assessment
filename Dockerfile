FROM debian:bookworm-slim

RUN apt-get update && apt-get install -y --no-install-recommends bash fortune-mod fortunes-min cowsay netcat-openbsd && rm -rf /var/lib/apt/lists/*

ENV PATH="/usr/games:${PATH}"

RUN groupadd -g 10001 wisecow && useradd -u 10001 -g 10001 wisecow

WORKDIR /app

COPY wisecow.sh /app/wisecow.sh

RUN chmod +x wisecow.sh && chown -R wisecow:wisecow /app 

USER wisecow 

EXPOSE 4499 

CMD ["./wisecow.sh"]
