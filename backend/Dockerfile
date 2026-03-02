FROM golang:1.23-alpine AS builder
WORKDIR /app

COPY go.mod go.sum ./
RUN go mod download

COPY . .
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /app/atm ./main.go

FROM alpine:3.20
WORKDIR /app

RUN apk add --no-cache ca-certificates tzdata && adduser -D -u 10001 atm

COPY --from=builder /app/atm ./atm
RUN mkdir -p /app/uploads && chown -R atm:atm /app

USER atm

EXPOSE 8080
CMD ["./atm"]
