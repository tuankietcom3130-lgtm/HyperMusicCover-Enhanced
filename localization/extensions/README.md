# Vietnamese localization preview: HMC-E and extensions

Build source: this branch (host translation commit c8371f12fe10bdb995d2020c639860187a4a2c2b).
Each extension is patched directly from its pinned upstream commit in build-suite.sh:
- [HyperCanvas](https://github.com/Lewewe/HyperCanvas/tree/27e79cc5bd33cd4088b55c65a421352d3505be81)
- [HyperImmersive](https://github.com/Lewewe/HyperImmersive/tree/995676b774a080129862d48e659c8e50f16374ad)
- [HyperRear](https://github.com/Lewewe/HyperRear/tree/631a7034c5fc31f46c83b04816deee8b6f7a796a)
- [HyperStanza](https://github.com/puhboo/HyperStanza/tree/ebe7faeef742a1533f329e93bf63aaa9b27c5d55)

All original licenses and notices remain in the corresponding source trees. The patches are translations and locale plumbing only, not changes to signature verification or component logic. The CI generates a new test certificate shared by all five APKs in that run. It is not an official signing key. No private key is published. On standard Android, a differently signed APK cannot update an existing installation. Future preview builds may have another test certificate. Download the suite together; avoid mixing differently signed official or preview APKs.

The runner SDK manager only provides API 37.2; the extension builds use the host's minor compile SDK, keeping minSdk and targetSdk untouched.
