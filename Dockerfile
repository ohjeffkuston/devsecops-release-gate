FROM golang:1.26-alpine@sha256:d34389256c71ba781b9caf896befc399bc5327885fe91de8d3edf449a6c04b2c AS build
WORKDIR /src
ENV CGO_ENABLED=0 GOTOOLCHAIN=local
COPY go.mod main.go main_test.go ./
RUN go test -trimpath ./... && go build -trimpath -o /release-demo .

FROM scratch
COPY --from=build /release-demo /release-demo
USER 65532:65532
EXPOSE 8080
ENTRYPOINT ["/release-demo"]
