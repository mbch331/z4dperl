# Controleert of client.pl compileert. Het programma wordt niet gestart:
# er is dus geen scherm, database of printer nodig.
use strict;
use warnings;
use FindBin;
use Test::More;

my $root = "$FindBin::Bin/..";

# Zonder deze modules kan client.pl niet compileren. Lokaal slaan we de test dan
# over; met Z4D_REQUIRE_CLIENT=1 (in CI) is een ontbrekende module een fout.
unless ( $ENV{Z4D_REQUIRE_CLIENT} )
{
	foreach my $module (qw(Tk DBI Net::Printer))
	{
		eval "require $module; 1"
			or plan skip_all => "$module is niet beschikbaar";
	}
}

my @inc = ( "-I$root" );
push( @inc, "-I$FindBin::Bin/lib" ) if $^O ne 'MSWin32';

my $cmd = join( ' ', map { qq("$_") } $^X, @inc, '-c', "$root/client.pl" );
my $output = `$cmd 2>&1`;
is( $?, 0, 'client.pl compileert' ) or diag( $output );

done_testing();
