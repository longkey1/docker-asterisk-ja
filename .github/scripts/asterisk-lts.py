import datetime
import json
import re
import subprocess


LIFECYCLE_URL = (
    "https://raw.githubusercontent.com/asterisk/documentation/main/"
    "docs/About-the-Project/Asterisk-Versions.md"
)
FIRST_ARCHIVE = {20: (20, 22, 0), 22: (22, 7, 0)}


def supported_lts(lifecycle, today):
    majors = set()
    for line in lifecycle.splitlines():
        if not line.startswith("|"):
            continue
        fields = [field.strip() for field in line.strip("|").split("|")]
        if len(fields) != 6 or fields[1] != "LTS":
            continue
        series = re.fullmatch(r"([0-9]+)\.x", fields[0])
        if not series or not re.fullmatch(r"\d{4}-\d{2}-\d{2}", fields[2]):
            continue
        released = datetime.date.fromisoformat(fields[2])
        end_of_life = datetime.date.fromisoformat(fields[4])
        if released <= today < end_of_life:
            majors.add(int(series[1]))
    if not majors:
        raise ValueError("No supported community LTS series found in the official lifecycle table")
    return majors


def select_releases(lifecycle, release_pages, today):
    majors = supported_lts(lifecycle, today)
    releases = set()
    for page in release_pages:
        for release in page:
            if release["draft"] or release["prerelease"]:
                continue
            tag = release["tag_name"]
            if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", tag):
                continue
            version = tuple(map(int, tag.split(".")))
            major = version[0]
            if major in majors and any(asset["name"] == f"asterisk-{tag}.tar.gz" for asset in release["assets"]):
                releases.add(version)

    rolling = {}
    for version in sorted(releases):
        rolling[version[0]] = version
    missing = majors - rolling.keys()
    if missing:
        raise ValueError(f"No source tarball found for supported LTS series {sorted(missing)}")

    def label(version):
        return ".".join(map(str, version))

    return {
        "versions": [
            label(version) for version in sorted(releases)
            if version >= FIRST_ARCHIVE.get(version[0], version) or version == rolling[version[0]]
        ],
        "rolling": [label(version) for version in rolling.values()],
    }


def main():
    lifecycle = subprocess.check_output(
        ["curl", "--fail", "--silent", "--show-error", "--location", "--retry", "3",
         "--max-time", "30", LIFECYCLE_URL],
        text=True,
    )
    pages = subprocess.check_output(
        ["gh", "api", "--paginate", "--slurp", "repos/asterisk/asterisk/releases?per_page=100"],
        text=True,
    )
    print(json.dumps(select_releases(lifecycle, json.loads(pages), datetime.datetime.now(datetime.UTC).date())))


if __name__ == "__main__":
    main()
