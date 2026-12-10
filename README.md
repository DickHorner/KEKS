<p align="center"><img src="assets/logo.webp" width="160" alt="K.E.K.S. cookie mascot with shopping list and basket"></p>
<h1 align="center">K.E.K.S.</h1>
<p align="center"><strong>Kein Einkaufschaos, Kein Stress</strong></p>
<p align="center">A simple, shared shopping list for Android. Free and open source.</p>
<p align="center">
  <a href="#the-idea">The idea</a> &middot;
  <a href="#planned-features">Features</a> &middot;
  <a href="#project-status">Status</a> &middot;
  <a href="#under-the-hood">Technology</a> &middot;
  <a href="#contributing">Contributing</a>
</p>

> **Early development:** K.E.K.S. is currently a project in early development. Experimental alpha builds are distributed through [GitHub Releases](https://github.com/DickHorner/KEKS/releases). The features below describe what we are building, not what has already shipped.

## The idea

You need milk. Someone else needs bread. Both of you need the same shopping list.

That should not require an account registration, a subscription or a tutorial.

K.E.K.S. is an independent, open-source project inspired by Agrama, a discontinued Android shopping list app. Its greatest feature was its simplicity. We want to bring that idea back to modern Android: create a list, add what you need, share it and go shopping.

**A shopping list. Not an inventory management system.**

## Planned features

| Feature | What it means in everyday use |
| --- | --- |
| Multiple lists | Keep separate lists for groceries, the hardware store or anything else. |
| Quick entry | Add items with minimal interaction and suggestions from previous purchases. |
| Quantities and units | Specify how much you need. |
| Check off items | Mark items as purchased, restore them or clear completed items. |
| Share by link | Invite family, friends or flatmates to a list. |
| Live synchronization | See changes from other participants without manual refreshing. |
| Offline use | Continue shopping without a connection; sync shared changes when back online. |
| No registration | Start locally without an account; share without entering an email or password. |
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
- [ ] Validate shared-list synchronization, access control and offline conflicts.
- [ ] Implement invitation links and shared-list management.
- [ ] Prepare a first installable release.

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
