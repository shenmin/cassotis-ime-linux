{ lib, fetchurl, gnutar, gzip, version }:

let
  # Both portable builds ship the same databases. Use just one archive and
  # accept only the two files documented for this release.
  release = "2.13.0";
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
  hash = "sha256-4OL62FCHSlYiiP7ZaDSok779692O5U+3jpXtP7ID3f8=";
  postFetch = ''
    mkdir -p "$out"
    cd "$out"
    ${gnutar}/bin/tar --use-compress-program=${gzip}/bin/gzip -xf "$downloadedFile" --strip-components=5 \
      ${bundle}/root/usr/share/cassotis-ime/dict_{sc,tc}.db
    sha256sum --check <<'SUMS'
    3ab33f82b894f1f8d220ea8c8d6d8c6f1850a8ac76d4c0eb01abf545d39edc94  dict_sc.db
    7a37ff07a84b610cc514d119b7c5f37c2a149d10250073820638e00b87f734a7  dict_tc.db
    SUMS
  '';
}
