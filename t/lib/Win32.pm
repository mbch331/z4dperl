package Win32;
# Minimale vervanging van Win32.pm, zodat client.pl ook buiten Windows
# gecompileerd kan worden. Wordt alleen door t/compile.t gebruikt.
use strict;
use warnings;
use Exporter 'import';

our @EXPORT = qw(NULL);

sub NULL ()   { 0 }
sub LoginName { 'ci' }

1;
