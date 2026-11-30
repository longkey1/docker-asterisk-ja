# docker-asterisk-ja

## Overview

Docker container for Asterisk PBX with Japanese language support.

- Supported Asterisk LTS series built from official source
- Based on Debian slim
- Japanese language sound files pre-installed
- Configurable language settings via environment variables
- Health check support
- Multi-architecture support (amd64, arm64)
- SMTP relay support via msmtp
- Multi-stage build for minimal image size

## Image

The image is published to GitHub Container Registry for `linux/amd64` and `linux/arm64`.

```sh
docker pull ghcr.io/longkey1/asterisk-ja:latest
```

## Usage

### 1. Extract default configuration files

The Asterisk package includes default configuration files. Extract them for customization:

```bash
# Create a temporary container
docker create --name asterisk-temp ghcr.io/longkey1/asterisk-ja:latest

# Copy default config files
docker cp asterisk-temp:/etc/asterisk/pjsip.conf ./pjsip.conf
docker cp asterisk-temp:/etc/asterisk/extensions.conf ./extensions.conf
docker cp asterisk-temp:/etc/asterisk/voicemail.conf ./voicemail.conf

# Remove temporary container
docker rm asterisk-temp
```

Edit these files with your SIP provider credentials and dialplan configuration.

### 2. Run the container

```bash
docker run -d \
  --name asterisk \
  -p 5060:5060/udp \
  -p 10000-10200:10000-10200/udp \
  -e ASTERISK_LANGUAGE=ja \
  -v $(pwd)/pjsip.conf:/etc/asterisk/pjsip.conf:ro \
  -v $(pwd)/extensions.conf:/etc/asterisk/extensions.conf:ro \
  -v $(pwd)/voicemail.conf:/etc/asterisk/voicemail.conf:ro \
  ghcr.io/longkey1/asterisk-ja:latest
```

### 3. Access Asterisk CLI

```bash
docker exec -it asterisk asterisk -r
```

## Tags and updates

GitHub Actions checks the [official support lifecycle](https://docs.asterisk.org/About-the-Project/Asterisk-Versions/) about once a week. It follows all supported community LTS series, including those receiving only security fixes. It adds new LTS series as they become available and stops rebuilding a series after it reaches end of life. You can also run the workflow from the Actions tab.

- `latest` follows the newest supported LTS series.
- Series tags such as `20`, `22`, and `24` follow the newest stable release in that series. Each series image is rebuilt with refreshed Debian packages even if the Asterisk version stays the same.
- Full version tags such as `24.0.0` and dated tags such as `24.0.0-20261201` identify archived builds. Backfill starts at `20.22.0` for 20 and `22.7.0` for 22. Subsequent LTS series are tracked from their first stable release. Published archive tags are retained.
- A push to `master` also publishes a `sha-xxxxxxx` tag for the newest supported LTS image.

See the [published image tags](https://github.com/users/longkey1/packages/container/package/asterisk-ja) and the [build history](https://github.com/longkey1/docker-asterisk-ja/actions/workflows/build_and_push_image.yml) for current releases.

Dependabot opens pull requests for Debian major updates. Successful builds and smoke tests on amd64 and arm64 enable automatic merging.

## Local build

Use the base image in `.base-image/Dockerfile` and the Asterisk version in `VERSION` for a local build. The default sound format is WAV.

```sh
docker build --build-arg BASE_IMAGE="$(sed -n 's/^FROM //p' .base-image/Dockerfile)" --build-arg ASTERISK_VERSION="$(cat VERSION)" -t asterisk-ja .

docker build --build-arg BASE_IMAGE="$(sed -n 's/^FROM //p' .base-image/Dockerfile)" --build-arg ASTERISK_VERSION="$(cat VERSION)" \
  --build-arg SOUND_FORMAT=gsm -t asterisk-ja .
```

## Configuration

### Environment Variables

The container supports the following environment variables:

- `ASTERISK_LANGUAGE` - Default language (default: `ja`)
  - Available: `en`, `es`, `fr`, `de`, `it`, `ja`, etc.
- `ASTERISK_LANGUAGE_PREFIX` - Enable language prefix (default: `yes`)
- `ASTERISK_TRANSMIT_SILENCE` - Transmit silence (default: `yes`)

Example:
```bash
docker run -e ASTERISK_LANGUAGE=en -e ASTERISK_LANGUAGE_PREFIX=no ...
```

### Configuration Files

The image includes default Asterisk configuration files. You can customize them by:

1. Extracting default files from the container (see Usage)
2. Editing them according to your needs
3. Mounting them as volumes when running the container

Key configuration files

- **pjsip.conf** - SIP configuration
- **extensions.conf** - Dialplan configuration
- **voicemail.conf** - Voicemail users (optional)
- **msmtprc** - SMTP relay configuration (optional)

### Port Mapping

- `5060/udp` - SIP signaling port
- `10000-10200/udp` - Example RTP media range. Set the matching range in `rtp.conf` or change the published ports to match your own configuration.

## Docker Compose

Copy the example compose file and start the service:

```bash
cp docker-compose.yml.example docker-compose.yml
docker-compose up -d
```

See `docker-compose.yml.example` for the configuration template.

## Default Settings

The container applies the following default settings at startup (if not already configured):

- **Local Build Version**: Built from official source (see VERSION file)
- **Language**: Japanese (ja) - configurable via `ASTERISK_LANGUAGE` environment variable
- **Sound Files**: Japanese language prompts pre-installed (WAV format by default)
  - Available formats: wav, gsm, ulaw, alaw, g722, sln16
  - Format can be selected at build time with `--build-arg SOUND_FORMAT=<format>`
- **Base Image**: Debian slim, selected by `.base-image/Dockerfile`

All other Asterisk settings remain at their installation defaults. Customize by mounting your own configuration files.

## Health Check

The container includes a health check that monitors:
- Asterisk process status
- CLI responsiveness

Check health status:

```bash
docker inspect --format='{{json .State.Health}}' asterisk
```

## Logs

View Asterisk logs:

```bash
docker logs -f asterisk
```
