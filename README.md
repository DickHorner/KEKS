<p align="center"><img src="assets/logo.webp" width="160" alt="K.E.K.S. cookie mascot with shopping list and basket"></p>
<h1 align="center">K.E.K.S.</h1>
<p align="center"><strong>Kein Einkaufschaos, Kein Stress</strong></p>
<p align="center">A simple, shared shopping list for Android. Free and open source.</p>
<p align="center">
  <a href="#the-idea">The idea</a> &middot;
  <a href="#features">Features</a> &middot;
  <a href="#project-status">Status</a> &middot;
  <a href="#under-the-hood">Technology</a> &middot;
  <a href="#contributing">Contributing</a>
</p>

> **Early development:** K.E.K.S. is currently a project in early development. Experimental alpha builds are distributed through [GitHub Releases](https://github.com/DickHorner/KEKS/releases). Local shopping features are implemented; shared-list support is still in development.

## The idea

You need milk. Someone else needs bread. Both of you need the same shopping list.

That should not require an account registration, a subscription or a tutorial.

K.E.K.S. is an independent, open-source project inspired by Agrama, a discontinued Android shopping list app. Its greatest feature was its simplicity. We want to bring that idea back to modern Android: create a list, add what you need, share it and go shopping.

**A shopping list. Not an inventory management system.**

## Features

| Feature | What it means in everyday use |
| --- | --- |
| Multiple lists | Keep separate lists for groceries, the hardware store or anything else. |
| Quick entry | Add items with minimal interaction and bilingual offline catalog and history suggestions. |
| Assortment profiles | Organize each list for supermarket, drugstore, hardware store or the familiar general view. |
| Shopping mode | Work through the list by shopping area and record purchase outcomes. |
| Quantities and units | Specify how much you need. |
| Check off items | Mark items as purchased, restore them or clear completed items. |
| Share by link | Shared QR/link implementation; cloud configuration and production acceptance pending. |
| Live synchronization | Firestore adapter tested in the emulator; cloud configuration and production acceptance pending. |
| Offline use | Local shopping works offline; shared offline synchronization is still under validation. |
| No registration | Local use requires no account; sharing uses anonymous technical identity in the debug implementation. |
| Light and dark themes | Use the appearance that suits you. |
| German and English | Start with two supported languages. |

### What we deliberately leave out

No ads, analytics, subscriptions, recipe recommendations, price comparisons or loyalty programs. No feature for the sake of having another feature.

The only cookies we want are on your shopping list.

## Project status

K.E.K.S. is being developed in small, testable steps.

- [x] Define product goals and document the reference app's observable technical characteristics.
- [x] Initialize the project repository.
- [x] Establish a working Android Flutter app and verify its build and tests.
- [x] Implement multiple independent local shopping lists.
- [x] Implement item history and suggestions.
- [x] Implement integer quantities and optional units.
- [x] Publish signed installable ARM64 alpha prereleases ([releases](https://github.com/DickHorner/KEKS/releases)).
- [x] Implement offline catalog, unit hints and merchandise groups ([#17](https://github.com/DickHorner/KEKS/issues/17)).
- [x] Implement local shopping sessions and outcomes ([#23](https://github.com/DickHorner/KEKS/issues/23)).
- [x] Integrate shared-list invitation and editing foundations in the debug/emulator entry point ([PR #30](https://github.com/DickHorner/KEKS/pull/30)).
- [ ] Complete production shared-list management, security and offline acceptance ([#21](https://github.com/DickHorner/KEKS/issues/21)); see [cloud setup and test plan](docs/firestore-live-test.md).
- [x] Integrate the Shopping-first catalog and shopping areas ([#35](https://github.com/DickHorner/KEKS/issues/35), [quality contract and evidence](docs/smart-shopping.md)).
- [x] Add per-list assortment profiles ([#33](https://github.com/DickHorner/KEKS/issues/33)).
- [x] Support local profile-specific area choices and explicit ambiguous concept selection ([#51](https://github.com/DickHorner/KEKS/issues/51)).

CI builds debug and optimized ARM64 test APKs. User-facing alpha releases are published only by an explicit maintainer workflow run on main with release notes. See [the build instructions](docs/bootstrap.md) and [alpha release / Obtainium setup](docs/alpha-releases.md). No stable release is available yet.

## Under the hood

The initial technical direction follows the simplicity of the original application while using independent source code and maintained upstream libraries.

| Component | Planned technology |
| --- | --- |
| Android app | [Flutter](https://flutter.dev/) / [Dart](https://dart.dev/) |
| Local-only lists | SQLite via sqflite |
| Shared lists | [Cloud Firestore](https://firebase.google.com/docs/firestore) |
| Authentication for sharing | [Firebase Anonymous Authentication](https://firebase.google.com/docs/auth) |

Private lists are intended to remain on the device. Shared lists are intended to use Firestore's offline cache, pending writes and real-time updates instead of a custom synchronization engine. Authorization rules, invitations and conflict behavior must be validated before release.

The application source code is open source. Cloud Firestore is a proprietary hosted service, not an open-source or self-hostable backend. Shared lists will depend on that service; local-only use is intended not to require it. Anonymous authentication still creates a technical identity for access control, without requiring the user to register manually.


## Contributing

Small, focused contributions are welcome. Keep the product simple, reuse established patterns and verify behavior with appropriate tests.

A useful feature must make shopping easier, not just make the feature list longer.

## Acknowledgments

K.E.K.S. takes inspiration from the original Agrama shopping list app and its focus on uncomplicated sharing. This project is independent, not an official successor or a fork. It does not incorporate Agrama's proprietary application code, artwork or backend configuration.

## License

New project contributions are licensed under the [GNU General Public License v3.0](LICENSE). Third-party dependencies retain their respective licenses.
