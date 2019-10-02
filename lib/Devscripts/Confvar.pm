# Perl wrapper for the shell devscripts configuration parser.

# Copyright 2018-2019 Nicolas Boulenguez <nicolas@debian.org>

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

package Devscripts::Confvar;
use strict;
use warnings;
use Dpkg::IPC qw(spawn);

###############
# Public part #
###############

# The main procedure is parse.

# It removes --no-?conf from ARGV if found as first element.

# First argument must be a reference to an undefined scalar variable,
# which will receive a --help snippet describing non-default settings.
# The text extends on multiple lines, without final new line.
# The variable is commonly named $modified_conf_msg.

# As described in devscripts.conf(5), if any key is defined in the
# environment, it is removed before processing the configuration files.

# Keys must be valid shell identifiers.
my $re_identifier       = '[A-Za-z](?:_?[A-Za-z0-9])*';
my $re_identifier_alone = "^$re_identifier\$";

# The following functions construct arguments for parse.

# str ('key', \$variable)
# str ('key', \$variable, 'valid')
# Before configuration, 'key' is assigned the contents of $variable
#   (which must be defined).
# If the configuration files set a different value for 'key',
#   $variable receives this new value.
# If a 'valid' extended regular expression is given, only maching values are
#   considered. The default value does not need to match.

my $re_bool       = '(no|yes)';
my $re_bool_alone = "^$re_bool\$";
# bool ('key', \$variable)
# Similar to str with valid=$re_bool_alone", but
# * interpret the previous content of $variable as a perl boolean
#   (undef is accepted and means false)
#   (die if it is 'yes' or 'no', 'no' meaning true).
# * assign a perl boolean to $variable, but only if its boolean value
#   must change (replacing 0 or undef with '' in the back of the
#   caller would only cause problems).

# These arguments are accepted for compatibility with existing
# scripts. Please avoid them in new scripts.

# pattern ('pattern', \&callback)
# Whenever key=value with key matching pattern,
# call callback(key, value).
# The pattern is used with both Perl and grep -E.

# params ('key', \@variable)
# If key exists in the configuration files, its value is expanded in
# the shell context into a word list, then each word is pushed to the
# given array reference.

# Shortcuts for global variables described in devscripts.conf(5).
sub check_dirname_level {
    return str('DEVSCRIPTS_CHECK_DIRNAME_LEVEL', @_, '^[012]$');
}

sub check_dirname_regex {
    return str('DEVSCRIPTS_CHECK_DIRNAME_REGEX', @_);
}
# Help providing consistent defaults across tools:
our $default_check_dirname_level = 1;
our $default_check_dirname_regex = 'PACKAGE(-.+)?';

##################
# Implementation #
##################

# Each argument constructor returns a hash containing these keys.
# * args: an array ref to command line arguments for the shell subprocess.
# * key_pattern               (regular expression)
#   Matching keys in the shell after processing are passed to:
# * process ('key', 'value')  (procedure)

# Use closures instead of passing the object as first parameter to its
# methods as usual.  This simplifies the source but duplicates some
# code for every instance. Changing this would be straightforward.

sub str {
    die unless scalar @_ == 2 or scalar @_ == 3;
    my ($key, $ref, $valid) = @_;
    die      unless $key =~ $re_identifier_alone;
    die $key unless ref $ref eq 'SCALAR';
    die $key unless defined $$ref;
    return {
        args        => [$valid ? "--valid=$valid" : (), "$key=$$ref",],
        key_pattern => qr/^$key$/,
        process     => sub { $$ref = $_[1]; },
    };
}

sub bool {
    die unless scalar @_ == 2;
    my ($key, $ref) = @_;
    die unless $key =~ $re_identifier_alone;
    die $key unless ref $ref eq 'SCALAR';
    die $key if defined $$ref and $$ref =~ $re_bool_alone;
    return {
        args => ["--valid=$re_bool_alone", "$key=" . ($$ref ? 'yes' : 'no'),],
        key_pattern => qr/^$key$/,
        process     => sub { $$ref = $_[1] eq 'yes'; },
    };
}

sub pattern {
    die unless scalar @_ == 2;
    my ($pattern, $ref) = @_;
    die unless ref $ref eq 'CODE';
    return {
        args        => ["--pattern=$pattern"],
        key_pattern => qr/^$pattern/,
        process     => $ref,
    };
}

sub params {
    die unless scalar @_ == 2;
    my ($key, $ref) = @_;
    die unless $key =~ $re_identifier_alone;
    die unless ref $ref eq 'ARRAY';
    return {
        args        => ["--expand=$key"],
        key_pattern => qr/^$key$/,
        process     => sub { push @$ref, $_[1]; },
    };
}

# This is only intended for tests.
our $confvar_sh = '/usr/share/devscripts/confvar.sh';

# Parse procedure.
sub parse {
    # Make the first argument consistent with the other ones.
    my $ref = shift;
    die unless ref $ref eq 'SCALAR';
    die if defined $$ref;
    unshift @_,
      {
        args        => [],
        key_pattern => qr/^MODIFIED_CONF_MSG$/,
        process     => sub { $$ref = $_[1]; },
      };

    my $output;
    spawn(
        to_string  => \$output,
        wait_child => 1,
        exec       => [
            $confvar_sh,
            (@ARGV and $ARGV[0] =~ '^--no-?conf$') ? shift @ARGV : (),
            map @{ $$_{args} }, @_,
        ],
    );

    my $splitter = qr/($re_identifier)=([^\0]*)\0/;
    while ($output =~ /$splitter/g) {
        my ($key, $value) = ($1, $2);
        foreach (@_) {
            if ($key =~ $$_{key_pattern}) {
                &{ $$_{process} }($key, $value);
                last;
            }
        }
    }
}

1;    # Module correctly initialized.
