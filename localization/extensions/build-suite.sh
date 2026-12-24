#!/usr/bin/env bash
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
ROOT="$PWD"
DIST="$ROOT/dist"
WORK="$RUNNER_TEMP/vi-suite-sources"
mkdir -p "$DIST" "$WORK"
umask 077
keyfile="$RUNNER_TEMP/hmc-vi-suite-test.p12"
password="$(openssl rand -hex 24)"
alias="vi-suite-preview"
keytool -genkeypair -keyalg RSA -keysize 3072 -validity 3650 -storetype PKCS12 \
  -keystore "$keyfile" -storepass "$password" -keypass "$password" -alias "$alias" \
  -dname "CN=HMC-E Vietnamese Test Suite" -noprompt
write_signing() {
  printf 'storeFile=%s\nstorePassword=%s\nkeyAlias=%s\nkeyPassword=%s\n' \
    "$keyfile" "$password" "$alias" "$password" > "$1/keystore.properties"
}
trap 'rm -f "$keyfile" "$ROOT/keystore.properties"; find "$WORK" -name keystore.properties -type f -delete' EXIT
write_signing "$ROOT"
SIGNER=""
aapt="$ANDROID_HOME/build-tools/36.0.0/aapt"
apksigner="$ANDROID_HOME/build-tools/36.0.0/apksigner"
printf 'HMC-E host source: %s\nBuild source and patches: %s\n' "c8371f12fe10bdb995d2020c639860187a4a2c2b" "$GITHUB_SHA" > "$DIST/versions.txt"
verify_apk() {
  local apk="$1" package="$2" sha badging
  sha="$("$apksigner" verify --print-certs "$apk" | tee "$apk.cert.txt" | awk -F': ' '/Signer #1 certificate SHA-256 digest:/{print $2}')"
  test -n "$sha"
  if [[ -z "$SIGNER" ]]; then SIGNER="$sha"; else test "$SIGNER" = "$sha"; fi
  badging="$("$aapt" dump badging "$apk")"
  printf '%s\n' "$badging" | grep -m1 "^package: name='$package' "
  printf '%s\n' "$badging" | grep -E "^locales: .*'vi([_-][^']*)?'"
  printf '%s\n' "$badging" | grep -m1 "^package: " >> "$DIST/versions.txt"
}
echo "::group::HMC-E host"
bash gradlew --no-daemon :app:testDebugUnitTest :app:assembleRelease -PmcFast=true --stacktrace
cp app/build/outputs/apk/release/app-release.apk "$DIST/HMCEnhanced-1.2.0-vi.apk"
verify_apk "$DIST/HMCEnhanced-1.2.0-vi.apk" top.yzc26623.HMCEnhanced
echo "::endgroup::"

build_extension() {
  local name="$1" repo="$2" pin="$3" version="$4" pkg="$5" module="$6" tests="$7"
  local src="$WORK/$name" patch="$ROOT/localization/extensions/$name-vi.patch" apkdir
  echo "::group::$name"
  git init -q "$src"
  git -C "$src" remote add origin "https://github.com/$repo.git"
  git -C "$src" fetch --depth 1 origin "$pin"
  git -C "$src" checkout --detach FETCH_HEAD
  test "$(git -C "$src" rev-parse HEAD)" = "$pin"
  git -C "$src" submodule update --init --recursive
  git -C "$src" -c core.whitespace=cr-at-eol apply --check "$patch"
  git -C "$src" -c core.whitespace=cr-at-eol apply "$patch"
  git -C "$src" -c core.whitespace=cr-at-eol diff --check
  # API 37.0 is not published by the runner SDK manager; compile against the host's 37.2 SDK.
  # This affects compilation only. The original minSdk/targetSdk and every runtime setting are retained.
  local gradle_file="$src/build.gradle.kts"
  if [[ "$module" == app ]]; then gradle_file="$src/app/build.gradle.kts"; fi
  grep -qE '^    compileSdk = 37
    (cd "$src" && JAVA_HOME="$JAVA_HOME_25_X64" bash gradlew --no-daemon "$tests" :app:assembleRelease --stacktrace)
    apkdir="$src/app/build/outputs/apk/release"
  else
    (cd "$src" && JAVA_HOME="$JAVA_HOME_25_X64" bash gradlew --no-daemon "$tests" assembleRelease --stacktrace)
    apkdir="$src/build/outputs/apk/release"
  fi
  mapfile -t apkfiles < <(find "$apkdir" -maxdepth 1 -type f -name '*.apk' ! -name '*unsigned*')
  test "${#apkfiles[@]}" -eq 1
  cp "${apkfiles[0]}" "$DIST/$name-$version-vi.apk"
  printf '\n%s source: %s @ %s\n' "$name" "$repo" "$pin" >> "$DIST/versions.txt"
  verify_apk "$DIST/$name-$version-vi.apk" "$pkg"
  echo "::endgroup::"
}
build_extension HyperCanvas Lewewe/HyperCanvas 27e79cc5bd33cd4088b55c65a421352d3505be81 0.2.0-beta com.yzc26623.HyperCanvas root testDebugUnitTest
build_extension HyperImmersive Lewewe/HyperImmersive 995676b774a080129862d48e659c8e50f16374ad 0.4.1-beta com.yzc26623.HyperImmersive app :app:testDebugUnitTest
build_extension HyperRear Lewewe/HyperRear 631a7034c5fc31f46c83b04816deee8b6f7a796a 0.6.2-beta com.yzc26623.HyperRear app :app:testDebugUnitTest
build_extension HyperStanza puhboo/HyperStanza ebe7faeef742a1533f329e93bf63aaa9b27c5d55 0.1.6-alpha com.puhboo.hyperstanza root testReleaseUnitTest
printf '\nAll five APKs signed by the same test certificate: %s\n' "$SIGNER" >> "$DIST/versions.txt"
(cd "$DIST" && sha256sum -- *.apk > SHA256SUMS)
echo "Same valid test signer verified for all five APKs."
 "$gradle_file"
  sed -i 's/^    compileSdk = 37$/    compileSdk { version = release(37) { minorApiLevel = 2 } }/' "$gradle_file"
  write_signing "$src"
  if [[ "$module" == app ]]; then
    (cd "$src" && JAVA_HOME="$JAVA_HOME_25_X64" bash gradlew --no-daemon "$tests" :app:assembleRelease --stacktrace)
    apkdir="$src/app/build/outputs/apk/release"
  else
    (cd "$src" && JAVA_HOME="$JAVA_HOME_25_X64" bash gradlew --no-daemon "$tests" assembleRelease --stacktrace)
    apkdir="$src/build/outputs/apk/release"
  fi
  mapfile -t apkfiles < <(find "$apkdir" -maxdepth 1 -type f -name '*.apk' ! -name '*unsigned*')
  test "${#apkfiles[@]}" -eq 1
  cp "${apkfiles[0]}" "$DIST/$name-$version-vi.apk"
  printf '\n%s source: %s @ %s\n' "$name" "$repo" "$pin" >> "$DIST/versions.txt"
  verify_apk "$DIST/$name-$version-vi.apk" "$pkg"
  echo "::endgroup::"
}
build_extension HyperCanvas Lewewe/HyperCanvas 27e79cc5bd33cd4088b55c65a421352d3505be81 0.2.0-beta com.yzc26623.HyperCanvas root testDebugUnitTest
build_extension HyperImmersive Lewewe/HyperImmersive 995676b774a080129862d48e659c8e50f16374ad 0.4.1-beta com.yzc26623.HyperImmersive app :app:testDebugUnitTest
build_extension HyperRear Lewewe/HyperRear 631a7034c5fc31f46c83b04816deee8b6f7a796a 0.6.2-beta com.yzc26623.HyperRear app :app:testDebugUnitTest
build_extension HyperStanza puhboo/HyperStanza ebe7faeef742a1533f329e93bf63aaa9b27c5d55 0.1.6-alpha com.puhboo.hyperstanza root testReleaseUnitTest
printf '\nAll five APKs signed by the same test certificate: %s\n' "$SIGNER" >> "$DIST/versions.txt"
(cd "$DIST" && sha256sum -- *.apk > SHA256SUMS)
echo "Same valid test signer verified for all five APKs."
