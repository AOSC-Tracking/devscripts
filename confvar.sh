#!/bin/sh
# Parse devscripts configuration files for bash and other languages.

# Copyright 2018-2019 Nicolas Boulenguez <nicolas@debian.org>
# Copyright      2019 Paul Wise <pabs@debian.org>

# This program is free software; you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation; either version 3 of the License, or
# (at your option) any later version.

# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.

# You should have received a copy of the GNU General Public License
# along with this program. If not, see <https://www.gnu.org/licenses/>.


# devscripts.conf(5) requires that the configuration files are read by
# Bash, so this file expects three distinct modes of operation.

# Non-shell languages (currently, Perl), spawn this script in a subprocess.
# * Arguments are passed to the subprocess via its command line.
# * If their first argument is --no-?conf, they have to also pass it
#   manually, because there is no way to see the parent's command line
#   from here.
# * Each variable is compared with its default value after
#   configuration. If the values differ, the new value is written on
#   standard output as a KEY=VALUE null-terminated string.

# Bash scripts directly source this file with a '.' command.
# * Arguments are passed to the confvar_parse() shell function.
# * If the first command line argument is --no-?conf, it is removed.
# * Variables are assigned as shell variables, either with the default
#   or with a configured value. Previously existing values are ignored.

# debrsign declares that it is a POSIX shell script, and is
# interpreted by dash. It should do like other non-bash languages, but
# * for decades, noone has noticed that it was not parsing
#   bash-specific constructs.
# * devscripts maintainers aim at a more simple configuration syntax
#   (https://bugs.debian.org/cgi-bin/bugreport.cgi?bug=863118).
# So it makes sense to allow debrsign to source this file, which must
# contain no bashism.

# Arguments:

# KEY=DEFAULT
#   KEY must be a shell identifier, matching the following (extended,
#   anchored) regular expression.
confvar_re_key='[A-Za-z](_?[A-Za-z0-9])*'
#   The DEFAULT string is assigned to KEY before processing.
#
# --valid=VALID
#   VALID must be a POSIX (extended, unanchored) regular expression.
#   If the value of next KEY does not match VALID after processing,
#   reset it to DEFAULT (even if DEFAULT itself does not match).
#   For example,
#   --valid=            accepts any value. Equivalent to no --valid.
#   --valid=.           requires a non-empty value
#   --valid=^(no|yes)$  require a boolean as described by devscripts.conf(5)

# The special variable MODIFIED_CONF_MSG is also constructed and
# written to standard output for other languages, for later inclusion
# at the end of the --help message (it does not end with a new line).

# For consistent handling of the variables described by
# devscripts.conf, you may expand this among arguments.
confvar_devscripts_check_dirname_level='--valid=[012]$ DEVSCRIPTS_CHECK_DIRNAME_LEVEL=1'
confvar_devscripts_check_dirname_regex='DEVSCRIPTS_CHECK_DIRNAME_REGEX=PACKAGE(-.+)?'

# These arguments are accepted for compatibility with existing
# debuild and rmadison. Please avoid them in new scripts.
# --pattern=PATTERN
#   After processing, output all KEYs matching PATTERN.
#   No validation or default value.
# --expand=KEY
#   Expand $KEY into a word list in the shell context,
#   then output KEY=word for each word, with the same KEY.
#   No validation or default value.

##################
# Implementation #
##################

confvar_log() {
    MODIFIED_CONF_MSG="$MODIFIED_CONF_MSG
  $1"
}
confvar_error() {               # message
    echo "error: $0: $1" 1>&2
    exit 1
}
confvar_warning() {             # message
    echo "warning: $0: $1" 1>&2
}
confvar_match() {
    # expr is too inconsistent (try 'length : length', '0 : 0', '"" :
    # abc', 'a* : b', 'a\$ : ba' for example).
    local status
    status=0
    echo -n "$2" | grep -E "$1" >/dev/null || status=$?
    case $status in
        0|1) return $status ;;
        *) confvar_error "grep -E '$1' failed" ;;
    esac
}
confvar_parse() {
    local argument default key pattern status valid value word

    MODIFIED_CONF_MSG=

    # Check command line syntax and assign default values.
    valid=
    for argument; do
        case "$argument" in
            --valid=*)
                [ -z "$valid" ] \
                    || confvar_error "$argument conflicts with $valid"
                valid="$argument"
                ;;
            --pattern=*)
                [ -z "$valid" ] \
                    || confvar_error "$valid cannot modify $argument"
                ;;
            --expand=*)
                [ -z "$valid" ] \
                    || confvar_error "$valid cannot modify $argument"
                confvar_match "^--expand=$confvar_re_key\$" "$argument" \
                    || confvar_error "$argument is not a shell identifier"
                ;;
            *)
                confvar_match "^$confvar_re_key=" "$argument" \
                    || confvar_error "unexpected argument: '$argument'"
                eval ${argument%%=*}=\"\$\{argument\#*=\}\"
                valid=
        esac
    done
    [ -z "$valid" ] || confvar_error "$valid cannot be the last argument"

    # Parse configuration files.
    if [ $confvar_noconf = yes ]; then
        confvar_log '(no configuration files read)'
    else
        for confvar_conffile in /etc/devscripts.conf "$HOME"/.devscripts; do
            if [ -r "$confvar_conffile" ]; then

                # Check a common mistake as discussed at
                # https://bugs.debian.org/cgi-bin/bugreport.cgi?bug=863118.
                status=0
                if confvar_match "^\s*$confvar_re_key=\s+[^#]" "$confvar_conffile"; then
                    confvar_error "The line(s) above match 'identifier= value'.
This implies that the shell will try to execute 'value',
which is probably not what you expect in a configuration file.
Please use 'identifier=value' or 'identifier=' depending on your intent."
                fi

                # Check syntax as discussed at
                # https://bugs.debian.org/cgi-bin/bugreport.cgi?bug=863118.
                bash -n "$confvar_conffile"

                . "$confvar_conffile"
                # Variables with common names may be affected.
            fi
        done
    fi

    # Validate and write the log.
    valid=
    for argument; do
        case "$argument" in
            --valid=*)
                valid="${argument#*=}"
                ;;
            [!-]*)
                key="${argument%%=*}"
                default="${argument#*=}"
                eval value=\"\$$key\"
                if [ "$value" != "$default" ]; then
                    if [ -z "$valid" ] || confvar_match "$valid" "$value"; then
                        confvar_log "$key='$value' instead of '$default'"
                        $confvar_printf "$key=%s\0" "$value"
                    else
                        confvar_warning "$key='$value' ignored, should match '$valid'"
                        eval $key=\"\$default\"
                    fi
                fi
                valid=
                ;;
            --pattern=*)
                pattern="${argument#*=}"
                for key in `set | sed -n "s/=.*//;/$pattern/p"`; do
                    eval value=\"\$$key\"
                    confvar_log "$key='$value' has a key matching '$pattern'"
                    $confvar_printf "$key=%s\0" "$value"
                done
                ;;
            --expand=*)
                key="${argument#*=}"
                eval value=\"\$\{$key:-\}\"
                for word in $value; do
                    confvar_log "$key expands into words: '$word'"
                    $confvar_printf "$key=%s\0" "$word"
                done
        esac
    done

    # Finalize the --help message.
    [ -n "$MODIFIED_CONF_MSG" ] || confvar_log '(none)'
    MODIFIED_CONF_MSG="Default settings modified by devscripts configuration files:$MODIFIED_CONF_MSG"
    $confvar_printf 'MODIFIED_CONF_MSG=%s\0' "$MODIFIED_CONF_MSG"
}

case "${1:-}" in
    --noconf | --no-conf)
        shift
        confvar_noconf=yes
        ;;
    *)
        confvar_noconf=no
        ;;
esac

if [ "${0##*/}" = confvar.sh ]; then
    set -Cefu
    confvar_printf=printf
    confvar_parse "$@"
else
    confvar_printf=true
fi
