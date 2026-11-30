# docker-asterisk-ja

## Overview

Docker container for Asterisk PBX with Japanese language support.

- Asterisk 22 LTS built from official source
- Based on Debian Trixie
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

GitHub Actions checks for Asterisk 22 LTS releases about once a week. It publishes missing stable versions from `22.7.0` onward for amd64 and arm64. Use **Run workflow** in the Actions tab to check manually. A push to `master` also rebuilds the newest Asterisk 22 release, so changes to the image can be published immediately. Scheduled builds also rebuild `latest` with refreshed Debian packages when the Asterisk version stays the same. Existing version tags remain available as published.

- `latest` - Newest published Asterisk 22 LTS version
- `22.7.0` - Specific Asterisk version
- `22.7.0-20251226` - Version with build date
- `sha-xxxxxxx` - Git commit SHA

## Local build

Use the base image in `.base-image` and the Asterisk version in `VERSION` for a local build. The default sound format is WAV.

```sh
docker build --build-arg BASE_IMAGE="$(cat .base-image)" --build-arg ASTERISK_VERSION="$(cat VERSION)" -t asterisk-ja .

docker build --build-arg BASE_IMAGE="$(cat .base-image)" --build-arg ASTERISK_VERSION="$(cat VERSION)" \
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
- **Base Image**: Debian Trixie, selected by `.base-image`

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
