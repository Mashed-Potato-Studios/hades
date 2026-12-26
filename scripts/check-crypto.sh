#!/bin/sh
# Fails when code outside tests uses Blood's own cryptography or tls. Only SipKey stays: it
# guards hash tables against flooding and protects no secret. Comments and package.blood do not count.
set -eu
here="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
find "$here" -type f -name '*.blood' \
    ! -path '*/.git/*' ! -path '*/.blood/*' \
    ! -name '*_tests.blood' ! -name 'package.blood' \
    -exec perl -e '
my $bad = 0;
for my $file (@ARGV) {
    open my $fh, "<", $file or die "$file: $!\n";
    local $/;
    my $src = <$fh>;
    close $fh;
    my $clean = "";
    my $n = length $src;
    my $i = 0;
    while ($i < $n) {
        my $c = substr($src, $i, 1);
        my $two = substr($src, $i, 2);
        my $three = substr($src, $i, 3);
        if ($two eq "//") {
            while ($i < $n && substr($src, $i, 1) ne "\n") { $i++; }
            next;
        }
        if ($three eq "r#\"") {
            $i += 3;
            $clean .= "   ";
            while ($i < $n) {
                if (substr($src, $i, 2) eq "\"#") { $i += 2; $clean .= "  "; last; }
                my $d = substr($src, $i, 1);
                $clean .= $d eq "\n" ? "\n" : " ";
                $i++;
            }
            next;
        }
        if ($c eq "\"") {
            $i++;
            $clean .= " ";
            while ($i < $n) {
                my $d = substr($src, $i, 1);
                if ($d eq "\\") {
                    $i += 2;
                    $clean .= "  ";
                    next;
                }
                $i++;
                $clean .= $d eq "\n" ? "\n" : " ";
                last if $d eq "\"";
            }
            next;
        }
        $clean .= $c;
        $i++;
    }
    my @lines = split /\n/, $clean, -1;
    for my $k (0 .. $#lines) {
        my $line = $lines[$k];
        my $where = $k + 1;
        if ($line =~ /std\.crypto\.(?!SipKey\b)/) {
            print "$file:$where: uses std.crypto other than SipKey\n";
            $bad = 1;
        }
        if ($line =~ /(?:^|[^A-Za-z0-9_])tls\./) {
            print "$file:$where: uses tls.\n";
            $bad = 1;
        }
    }
}
exit $bad;
' {} +
