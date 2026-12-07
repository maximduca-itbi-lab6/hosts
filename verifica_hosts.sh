#!/usr/bin/env bash
# Ubuntu: dig face interogarea DNS, iar Perl compară adresele în format binar.
server=${1:-1.1.1.1}
fisier=${2:-/etc/hosts}
if [[ ! -r "$fisier" ]] || ! command -v dig >/dev/null || ! command -v perl >/dev/null; then
    echo "Verifică fișierul de intrare și instalarea dig și perl." >&2
    exit 2
fi

rezultat=0
while IFS= read -r linie || [[ -n "$linie" ]]; do
    read -r -a campuri <<< "${linie%%#*}"
    for nume in "${campuri[@]:1}"; do
        ip=${campuri[0]}
        dns=$server
        if [[ "$ip" == *:* ]]; then
            tip=AAAA
        else
            tip=A
        fi
        if ! raspuns=$(dig -r "@$dns" -q "$nume" -t "$tip" +time=2 +tries=1 +noall +comments +answer); then
            echo "EROARE DNS  $nume ($dns)"
            rezultat=2
        elif [[ "$raspuns" == *"status: NXDOMAIN,"* ]]; then
            echo "FĂRĂ NUME DNS  $nume ($ip)"
            (( rezultat < 1 )) && rezultat=1
        elif [[ "$raspuns" != *"status: NOERROR,"* ]]; then
            echo "EROARE DNS  $nume ($dns)"
            rezultat=2
        elif perl -MSocket=AF_INET,AF_INET6,inet_pton -e '
            my ($ip, $tip) = @ARGV;
            my $familie = $tip eq "A" ? AF_INET : AF_INET6;
            my $cautata = inet_pton($familie, $ip);
            exit 1 unless defined $cautata;
            while (<STDIN>) {
                my @rr = split;
                next unless @rr == 5 && $rr[2] eq "IN" && $rr[3] eq $tip;
                my $adresa = inet_pton($familie, $rr[4]);
                exit 0 if defined $adresa && $adresa eq $cautata;
            }
            exit 1;
        ' "$ip" "$tip" <<< "$raspuns"; then
            echo "OK  $nume $ip"
        else
            echo "NECONFIRMAT  $nume $ip"
            (( rezultat < 1 )) && rezultat=1
        fi
    done
done < "$fisier"
exit "$rezultat"
