# Tests voor de controlefuncties in algvars.pm
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/..";
use Test::More;
use algvars;

binmode( Test::More->builder->$_, ':encoding(UTF-8)' )
	foreach qw(output failure_output todo_output);

# Vast jaar, zodat de uitkomst niet afhangt van de dag waarop de test draait
our $current_year = 2026;
our @velddef;

# Voer een controle uit op een record. Geeft (goedgekeurd?, waarde na afloop)
sub check
{
	my ( $sub, $key, $value, %rest ) = @_;
	my $record = { $key => $value, %rest };
	my $ok = $sub->( $record ) ? 1 : 0;
	return [ $ok, $record->{$key} ];
}

subtest 'velddef' => sub {
	my %seen;
	foreach my $veld (@velddef)
	{
		ok( !$seen{$veld->{key}}++, "$veld->{key} is uniek" );
		ok( defined &{$veld->{check}}, "$veld->{key} heeft een bestaande controle" );
	}
};

subtest 'hulpfuncties' => sub {
	is( trim( "  a b\t" ), 'a b', 'trim' );
	is_deeply( [ trim( ' a', 'b ' ) ], [ 'a', 'b' ], 'trim met een lijst' );
	is( tolower( 'AbC' ), 'abc', 'tolower' );
	is( dattim2str( '00-05-31', '15:20' ), '00-05-31 15:20', 'dattim2str' );
};

subtest 'chk_datum: geldige formaten' => sub {
	foreach my $in (qw(
		1973-05-08 08-05-1973 1973-5-08 08-5-1973
		1973-05-8  8-05-1973  1973-5-8  8-5-1973
		73-05-08   08-05-73   73-5-08   08-5-73
		73-05-8    8-05-73    73-5-8    8-5-73
		19730508   08051973   730508    080573
		1973/05/08 8/5/1973
	))
	{
		is( chk_datum( $in ), '1973-05-08', "invoer $in" );
	}
	is( chk_datum( ' 08-05-1973 ' ), '1973-05-08', 'spaties eromheen' );
	is( chk_datum( '08-05-00' ), '2000-05-08', 'jaar 00 is 2000' );
	is( chk_datum( '29-02-2024' ), '2024-02-29', 'schrikkeljaar' );
	is( chk_datum( '29-02-2000' ), '2000-02-29', 'schrikkeljaar 2000' );
	is( chk_datum( '08-05-2010' ), '2010-05-08', 'jaar na 2000' );
};

subtest 'chk_datum: ongeldige invoer' => sub {
	foreach my $in (qw(01-02-03 010203 1899-01-01 2027-01-01 1973-05 1973-5-8-1 1973 abc
		1973-13-08 1973-00-08 1973-05-00 1973-02-31 31-04-1973 19731308 99-99-99
		2023-02-29 1900-02-29))
	{
		is( chk_datum( $in ), 0, "invoer $in" );
	}
};

subtest 'chk_birth' => sub {
	is_deeply( check( \&chk_birth, birth => '' ), [ 1, '' ], 'mag leeg zijn' );
	is_deeply( check( \&chk_birth, birth => '8-5-1973' ), [ 1, '1973-05-08' ], 'wordt omgezet' );
	is_deeply( check( \&chk_birth, birth => '0000-00-00' ), [ 0, '0000-00-00' ], 'lege databasedatum' );
};

subtest 'chk_deelnemernr' => sub {
	is_deeply( check( \&chk_deelnemernr, deelnr => ' 12 ' ), [ 1, 12 ], 'numeriek' );
	is_deeply( check( \&chk_deelnemernr, deelnr => '' ), [ 1, 0 ], 'leeg wordt 0' );
	is_deeply( check( \&chk_deelnemernr, deelnr => '12a' ), [ 0, '12a' ], 'letters' );
};

subtest 'verplichte tekstvelden' => sub {
	my %checks = (
		naam	=> \&chk_naam,
		adres	=> \&chk_adres,
		woonpl	=> \&chk_woonpl,
		land	=> \&chk_land,
	);
	foreach my $key ( sort keys %checks )
	{
		is_deeply( check( $checks{$key}, $key, ' José ' ), [ 1, 'José' ], "$key: accenten en trim" );
		is_deeply( check( $checks{$key}, $key, "D'Hondt-2" ), [ 1, "D'Hondt-2" ], "$key: leestekens" );
		is_deeply( check( $checks{$key}, $key, ' ' ), [ 0, '' ], "$key: leeg" );
		is_deeply( check( $checks{$key}, $key, 'a;b' ), [ 0, 'a;b' ], "$key: verboden teken" );
	}
};

subtest 'chk_post' => sub {
	my @nl = ( land => 'Nederland' );
	is_deeply( check( \&chk_post, postcode => '', @nl ), [ 1, '' ], 'mag leeg zijn' );
	is_deeply( check( \&chk_post, postcode => '5551ab', @nl ), [ 1, '5551 AB' ], 'zonder spatie' );
	is_deeply( check( \&chk_post, postcode => ' 5551   ab ', @nl ), [ 1, '5551 AB' ], 'extra spaties' );
	is_deeply( check( \&chk_post, postcode => '555 AB', @nl ), [ 0, '555 AB' ], 'te kort' );
	is_deeply( check( \&chk_post, postcode => '3900', land => $_ ), [ 1, '3900' ], "alleen cijfers mag voor '$_'" )
		foreach ( 'België', 'belgië', 'Belgie', ' België ' );
	is_deeply( check( \&chk_post, postcode => '1234', land => $_ ), [ 0, '1234' ], "alleen cijfers mag niet voor '$_'" )
		foreach ( 'Nederland', '' );
};

subtest 'chk_telf' => sub {
	my %valid = (
		''		=> '',
		'2041234'	=> '040-2041234',
		'040-2041234'	=> '040-2041234',
		'040 2041234'	=> '040-2041234',
		'0497-512345'	=> '0497-512345',
		'0612345678'	=> '06-12345678',
		'06-12345678'	=> '06-12345678',
		'0032412345678'	=> '0032412345678',
		'003211234567'	=> '003211234567',
	);
	foreach my $in ( sort keys %valid )
	{
		is_deeply( check( \&chk_telf, telf => $in ), [ 1, $valid{$in} ], "'$in'" );
	}
	foreach my $in ( '123', '040-204123', '040-20412345', 'abc' )
	{
		is_deeply( check( \&chk_telf, telf => $in ), [ 0, $in ], "'$in' is ongeldig" );
	}
};

subtest 'aangemeld en medailles' => sub {
	is_deeply( check( \&chk_aangemeld, aangemeld => '20260601' ), [ 1, '20260601' ], 'aangemeld' );
	is_deeply( check( \&chk_aangemeld, aangemeld => '2026-06-01' ), [ 0, '2026-06-01' ], 'aangemeld met streepjes' );
	is_deeply( check( \&chk_medals, medail => ' 3 ' ), [ 1, '3' ], 'medailles' );
	is_deeply( check( \&chk_medals, medail => 'x' ), [ 0, 'x' ], 'medailles niet numeriek' );
};

subtest 'quoted: accenten via Ctrl-toetsen' => sub {
	my %accents = (
		"'" => 'áéíóú', '"' => 'áéíóú',
		';' => 'äëïöü', ':' => 'äëïöü',
		'`' => 'àèìòù', '~' => 'àèìòù',
	);
	foreach my $kar ( sort keys %accents )
	{
		my $result = '';
		foreach my $letter (qw(a e i o u))
		{
			my $text = "x${letter}e";
			quoted( FakeEntry->new( \$text, 2 ), $kar );
			$result .= substr( $text, 1, 1 );
			is( substr( $text, 2 ), 'e', "Ctrl+$kar laat de rest ongemoeid" );
		}
		is( $result, $accents{$kar}, "Ctrl+$kar" );
	}
	my $text = 'e';
	quoted( FakeEntry->new( \$text, 0 ), "'" );
	is( $text, 'e', 'cursor aan het begin: niets wijzigen' );
};

done_testing();

# Nagebootst Tk-invoerveld met een tekst en een cursorpositie
package FakeEntry;

sub new   { my ( $class, $text, $pos ) = @_; return bless { text => $text, pos => $pos }, $class; }
sub cget  { return $_[0]{text}; }
sub index { return $_[0]{pos}; }
