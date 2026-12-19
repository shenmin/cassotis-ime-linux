{ lib, fetchurl, gnutar, gzip, version }:

let
  # Both portable builds ship the same databases. Use just one archive and
  # accept only the two files documented for this release.
  release = "2.12.0";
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
  hash = "sha256-0asoNfueGAZJrtzCH259v7+XghWLf8N8zCraKT/bFU0=";
  postFetch = ''
    mkdir -p "$out"
    cd "$out"
    ${gnutar}/bin/tar --use-compress-program=${gzip}/bin/gzip -xf "$downloadedFile" --strip-components=5 \
      ${bundle}/root/usr/share/cassotis-ime/dict_{sc,tc}.db
    sha256sum --check <<'SUMS'
    467855a6b304cb0e68939a9c3f53ba40437a13a7396c985e10ca35326a7def92  dict_sc.db
    41a62f060ccf952fb284662528f7099ce859b074aa42e2865843381617cee644  dict_tc.db
    SUMS
  '';
}
