{ lib, fetchurl, gnutar, gzip, version }:

let
  # Both portable builds ship the same databases. Use just one archive and
  # accept only the two files documented for this release.
  release = "2.11.0";
  bundle = "cassotis-ime-linux-${release}-x86_64";
in
assert lib.assertMsg (version == release)
  "Update packaging/nix/dictionaries.nix for the new Cassotis release";
fetchurl {
  name = "cassotis-dictionaries-${release}";
  url = "https://github.com/shenmin/cassotis-ime-linux/releases/download/v${release}/${bundle}.tar.gz";
  downloadToTemp = true;
  recursiveHash = true;
  # nix hash path on a directory containing just the two regular database files.
  hash = "sha256-KPbhWuLRwNCokeZxnuwbgoPYERZkFMbq2CaiTlUfn44=";
  postFetch = ''
    mkdir -p "$out"
    cd "$out"
    ${gnutar}/bin/tar --use-compress-program=${gzip}/bin/gzip -xf "$downloadedFile" --strip-components=5 \
      ${bundle}/root/usr/share/cassotis-ime/dict_{sc,tc}.db
    sha256sum --check <<'SUMS'
    4e64ddc943019fc3a9857a15ef1fa2fe23d607f30dc79e580a70a94df2e31085  dict_sc.db
    6647b73c446af7d1d6aa52b7320e3a9ef2593cad7004f56715a0cbc57baaeb22  dict_tc.db
    SUMS
  '';
}
