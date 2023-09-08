#!/bin/bash
set -e

PROGNAME=${0##*/}

. @DATA_DIR@/devscripts.sh

if [ $# -gt 0 ]; then
    case $1 in
	-h|--help)
	    cat <<EOF
Usage: $PROGNAME [options] [<arg> ...]
Build package and generate build dependencies.
All args are passed to dpkg-buildpackage.
Options:
   -h, --help     This help
   -v, --version  Report version and exit
EOF
	    exit 1
	    ;;
	-v|--version)
	    echo "$PROGNAME wrapper for dpkg-depcheck:"
	    dpkg-depcheck --version
	    exit 1
	    ;;
    esac
fi

if ! [ -x debian/rules ]; then
    error "must be run in the source package directory"
    exit 1
fi

if ! dpkg -L build-essential > /dev/null 2>&1
then
    echo "You must have the build-essential package installed to use $PROGNAME
You can try running the dpkg-depcheck program directly as:
dpkg-depcheck --all dpkg-buildpackage -us -uc -b -rfakeroot $*" >&2
    exit 1
fi

echo "Warning: if this program hangs, kill it and read the manpage!" >&2
dpkg-depcheck -b dpkg-buildpackage -us -uc -b "$@"
