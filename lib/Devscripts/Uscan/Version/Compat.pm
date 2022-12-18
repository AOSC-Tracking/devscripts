package Devscripts::Uscan::Version::Compat;

=pod

=head1 NAME

Devscripts::Uscan::Version::Compat - Semver compatibility functions

=head1 DESCRIPTION

Devscripts::Uscan::Version::Compat exposes three functions:

=over

=item * B<compatFilter($ref, @hrefs)> return only semver-compatible versions from
list of available upstream version:

=over

=item * if B<$ref> is >= 1.0.0, only versions with the same first digit are
accepted>,

=item * if B<$ref> is < 1.0.0, only version with the same second digit are
accepted I<(and of course the first which is 0)>.

=back

=item * B<compatOrder($ref, @hrefs)> reorder versions with priority to versions
that are more semver-compatible. Example:

=over

=item * if current version is 8.1.4 and available versions are 8.2.0, 8.1.5,
8.0.0, B<compatOrder> will return in this order: 8.1.5, 8.2.0, 8.0.0.

=back

B<compatOrder> isn't used by `B<uscan --download-compat-version>` but only when
a watch-source component requires a compatible version:

  Component: foo
  #...
  Version-Constraint: compat

=back

=cut

use strict;
use Devscripts::Uscan::Output;
use Dpkg::Version;
use Moo::Role;

# Main function
sub compatFilterAndOrder {
    my $self = shift;
    return $self->compatOrder($_[0], compatFilter(@_));
}

# I - FILTER
sub compatFilter {
    my ($self, $ref, @hrefs) = @_;
    my @r = vSplitDigit($ref);
    @hrefs = grep {
        my @a = vSplitDigit($_->[1]);
        # First digit must match
        my $res = ($a[0] ne $r[0])
          ? 0
          # If first digit is 0, second must match
          : ($r[0] == 0 and $a[1] ne $r[1]) ? 0
          # Then version is accepted
          : 1;
        uscan_debug "Compatibility version: $_->[1] => "
          . ($res ? '' : 'not ')
          . 'compatible';
        $res;
    } @hrefs;
    return @hrefs;
}

# II - ORDER
sub compatOrder {
    my ($self, $ref, @hrefs) = @_;
    my @r = vSplitDigit($ref);

    # Remove common digits
    my $z = 0;
    if ($r[0] == 0) {
        $z = 1;
        shift @r;
    }
    shift @r;

    @hrefs = sort {
        my @a = vSplitDigit($a->[1]);
        my @b = vSplitDigit($b->[1]);
        # Compare first digit that may mismatch after filter
        shift @a;
        shift @b;
        if ($z) {
            shift @a;
            shift @b;
        }
        # Get digit to compare
        my ($i, $j) = (shift @a, shift @b);
        my $res
          # Same second digit is prefered (or third if version is 0.*)
          = (@r and $j == $r[0] and $i != $r[0])
          ? 1
          : (@r and $i == $r[0] and $j != $r[0]) ? -1
          # Else normal sort
          : version_compare_part($b->[1], $a->[1]);
        print STDERR "# $a->[1] <=> $b->[1]: $res # $r[0] $i $j\n";
        $res;
    } @hrefs;
    print Dumper([map { $_->[1] } @hrefs]);
    use Data::Dumper;
    return @hrefs;
}

sub vSplitDigit {
    my @res = version_split_digits(shift);
    return (grep { /\d+/ } @res);
}

1;
__END__
=pod

=head1 SEE ALSO

L<uscan(1)>

=head1 AUTHOR

Xavier Guimard <yadd@debian.org>

=head1 COPYRIGHT AND LICENSE

Copyright (C) 2021 by Xavier Guimard

This library is free software; you can redistribute it and/or modify
it under the same terms as Perl itself, either Perl version 5.32.1 or,
at your option, any later version of Perl 5 you may have available.

=cut
