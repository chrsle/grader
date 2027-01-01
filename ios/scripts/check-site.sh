#!/bin/sh
# Stops a Release build that would ship without a real server behind it.
# Usage: check-site.sh [address]   With no address, reads ios/Config/Site.xcconfig.
site=${1-$(sed -n 's/^GRADER_SITE *= *//p' "$(dirname "$0")/../Config/Site.xcconfig" | sed 's/\$()//')}
case "$site" in
  *REPLACE-WITH* | *localhost* | *127.0.0.1*) ;;
  https://?*.?*) echo "$site"; exit 0 ;;
esac
echo "error: GRADER_SITE in ios/Config/Site.xcconfig must be the https:// address of your deployed site. It is \"$site\"." >&2
exit 1
