#!/bin/sh

# Output arch (tla) archive names, with support for branches

# Copyright (C) 2005 Colin Watson <cjwatson@debian.org>

# This program is free software; you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation; either version 2, or (at your option) any
# later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program. If not, see <https://www.gnu.org/licenses/>.

if ! cmd=$(command -V tla); then
	printf "%s\n" "$cmd"
	exit 1
fi

me=$(tla tree-version)

if [ $# -ne 0 ]; then
	wanted=$1
	archive=$(tla parse-package-name --arch "$me")
	category=$(tla parse-package-name --category "$me")
	case $wanted in
		*--*)
			printf "%s/%s--%s\n" "$archive" "$category" "$wanted"
			;;
		*)
			version=$(tla parse-package-name --vsn "$me")
			printf "%s/%s--%s--%s\n" \
				"$archive" "$category" "$wanted" "$version"
	esac
else
	printf "%s\n" "$me"
fi
