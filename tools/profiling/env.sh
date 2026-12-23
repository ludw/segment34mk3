# Paths shared by the profiling scripts. Source it; override any variable beforehand.
CIQ_WORK=${CIQ_WORK:-$HOME/.ciq-profiling}       # everything downloaded or generated lives here
SDK=${SDK:-$CIQ_WORK/sdk}                         # Connect IQ SDK (the folder holding bin/)
DEV_KEY=${DEV_KEY:-$CIQ_WORK/developer_key.der}   # signing key; a throwaway one is fine
# Java ignores $HOME, so point it at the folder whose .Garmin holds the device files.
if [ -z "${CIQ_HOME:-}" ]; then
    CIQ_HOME=$HOME
    [ -d "$CIQ_WORK/home/.Garmin" ] && CIQ_HOME=$CIQ_WORK/home
fi
PROFILING=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO=$(cd "$PROFILING/../.." && pwd)
export CIQ_WORK SDK DEV_KEY CIQ_HOME REPO

ciq_java() { java -Duser.home="$CIQ_HOME" "$@"; }
monkeyc() { ciq_java -Xms1g -Dfile.encoding=UTF-8 -Dapple.awt.UIElement=true -jar "$SDK/bin/monkeybrains.jar" "$@"; }
