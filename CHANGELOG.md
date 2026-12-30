# Changelog

## [2.8.0](https://github.com/it-works-on-local-dev/skills/compare/v2.7.0...v2.8.0) (2026-12-30)


### Features

* take the reviewer as an optional parameter in ship, beads-ship and beads-run ([#92](https://github.com/it-works-on-local-dev/skills/issues/92)) ([0138f06](https://github.com/it-works-on-local-dev/skills/commit/0138f0677ae1accfa488b51218de45fd519bcd03))

## [2.7.0](https://github.com/it-works-on-local-dev/skills/compare/v2.6.0...v2.7.0) (2026-12-22)


### Features

* offer to run unchanged re-test steps in beads-ship ([#89](https://github.com/it-works-on-local-dev/skills/issues/89)) ([a6ab510](https://github.com/it-works-on-local-dev/skills/commit/a6ab5101e43e2e7df68d14d5530ae825703c3376))

## [2.6.0](https://github.com/it-works-on-local-dev/skills/compare/v2.5.0...v2.6.0) (2026-12-19)


### Features

* have setup remove Beads' git hooks and pin Dolt auto-push off ([#86](https://github.com/it-works-on-local-dev/skills/issues/86)) ([9e10cfa](https://github.com/it-works-on-local-dev/skills/commit/9e10cfab07ec2e0770cea7a81ff479b3f29add67))


### Bug Fixes

* list only the stub's runnable engines in its /review comment ([#84](https://github.com/it-works-on-local-dev/skills/issues/84)) ([6edf018](https://github.com/it-works-on-local-dev/skills/commit/6edf018b33e87124b66cac713d3cec2a3619fabf))

## [2.5.0](https://github.com/it-works-on-local-dev/skills/compare/v2.4.0...v2.5.0) (2026-12-13)


### Features

* add beads-run, a driver that runs Beads waves unattended ([#75](https://github.com/it-works-on-local-dev/skills/issues/75)) ([9045eb5](https://github.com/it-works-on-local-dev/skills/commit/9045eb59bb8ab572618b7872e9d8f77a43fc64d4))


### Bug Fixes

* make the Beads scripts work on Windows ([#74](https://github.com/it-works-on-local-dev/skills/issues/74)) ([c3c5271](https://github.com/it-works-on-local-dev/skills/commit/c3c5271d3ecccdd504b863b1a5279f2a4ff4d5d1))
* request a review in a way Git Bash on Windows can't rewrite ([#77](https://github.com/it-works-on-local-dev/skills/issues/77)) ([c67186e](https://github.com/it-works-on-local-dev/skills/commit/c67186eac3f44dcd03546e6f93af4b1f1a08cd79))

## [2.4.0](https://github.com/it-works-on-local-dev/skills/compare/v2.3.0...v2.4.0) (2026-12-13)


### Features

* carry acceptance criteria through the Beads skills and move skill detail into reference files and scripts ([#72](https://github.com/it-works-on-local-dev/skills/issues/72)) ([ba9f0a9](https://github.com/it-works-on-local-dev/skills/commit/ba9f0a9e5e6029494b8c2828cf99878a886d5f78))

## [2.3.0](https://github.com/it-works-on-local-dev/skills/compare/v2.2.0...v2.3.0) (2026-12-08)


### Features

* offer Antigravity as a review engine in setup and the PR skills ([#70](https://github.com/it-works-on-local-dev/skills/issues/70)) ([009e657](https://github.com/it-works-on-local-dev/skills/commit/009e657165c6606d081089d375ecd53b390cf93c))

## [2.2.0](https://github.com/it-works-on-local-dev/skills/compare/v2.1.0...v2.2.0) (2026-12-02)


### Features

* have setup offer to clean up what bd init writes ([#68](https://github.com/it-works-on-local-dev/skills/issues/68)) ([e5fd2bd](https://github.com/it-works-on-local-dev/skills/commit/e5fd2bd9bad5254fb088b2137cb49459d597564c))


### Bug Fixes

* keep a /review on a Dependabot PR off the review stub's self-hosted runners ([#69](https://github.com/it-works-on-local-dev/skills/issues/69)) ([e81b9ad](https://github.com/it-works-on-local-dev/skills/commit/e81b9ad4cf454899b4b78cc2fda81870e96176d6))
* name the summarize-and-test session only once the plan is built ([#66](https://github.com/it-works-on-local-dev/skills/issues/66)) ([d9229a1](https://github.com/it-works-on-local-dev/skills/commit/d9229a169921fd8b65090bbd024539415e48296a))

## [2.1.0](https://github.com/it-works-on-local-dev/skills/compare/v2.0.0...v2.1.0) (2026-11-26)


### Features

* have implement start without asking for names, and count every beads-ship run ([#65](https://github.com/it-works-on-local-dev/skills/issues/65)) ([491cf9d](https://github.com/it-works-on-local-dev/skills/commit/491cf9db776f5af2f0a6fb111d7ef91559899c2a))
* rename start to implement and create-pr to ship ([#63](https://github.com/it-works-on-local-dev/skills/issues/63)) ([1436ec3](https://github.com/it-works-on-local-dev/skills/commit/1436ec388cb077301e73c08400017b3a7caea066))

## [2.0.0](https://github.com/it-works-on-local-dev/skills/compare/v1.8.0...v2.0.0) (2026-11-24)


### ⚠ BREAKING CHANGES

* rename five skills to verb-first names ([#60](https://github.com/it-works-on-local-dev/skills/issues/60))

### Features

* have beads-ship watch its PRs and offer the next run here or in a new session ([#62](https://github.com/it-works-on-local-dev/skills/issues/62)) ([ef2d9c4](https://github.com/it-works-on-local-dev/skills/commit/ef2d9c469630839b0d84f7c8d6496bbec2c2338c))
* rename five skills to verb-first names ([#60](https://github.com/it-works-on-local-dev/skills/issues/60)) ([326a8a0](https://github.com/it-works-on-local-dev/skills/commit/326a8a08c71e579e9e3958c5762c9558a7f1412f))

## [1.8.0](https://github.com/it-works-on-local-dev/skills/compare/v1.7.0...v1.8.0) (2026-11-15)


### Features

* have plan-digest end with the next command, from a plan file grill-me writes ([#59](https://github.com/it-works-on-local-dev/skills/issues/59)) ([46e71a8](https://github.com/it-works-on-local-dev/skills/commit/46e71a816a2c09c7267125dc9373f9fe97206fcc))


### Bug Fixes

* keep manual re-test results current in the plan ([#57](https://github.com/it-works-on-local-dev/skills/issues/57)) ([0ac6d3b](https://github.com/it-works-on-local-dev/skills/commit/0ac6d3be4e3f7d48238a1c22428706f494eaa723))
* write out every test step, re-tests included, and take pass or fail as a typed reply ([#55](https://github.com/it-works-on-local-dev/skills/issues/55)) ([88dd6aa](https://github.com/it-works-on-local-dev/skills/commit/88dd6aa5a5e573580bed4c870138fb8f92310266))

## [1.7.0](https://github.com/it-works-on-local-dev/skills/compare/v1.6.0...v1.7.0) (2026-11-07)


### Features

* have setup pass the review's runner from a repository variable ([#49](https://github.com/it-works-on-local-dev/skills/issues/49)) ([9e4e1be](https://github.com/it-works-on-local-dev/skills/commit/9e4e1be8af81a62bbb3bfba488ba96489b36078a))

## [1.6.0](https://github.com/it-works-on-local-dev/skills/compare/v1.5.0...v1.6.0) (2026-11-06)


### Features

* support v2 of the code-review workflow, with Claude or Codex, while v1 stubs keep working ([#51](https://github.com/it-works-on-local-dev/skills/issues/51)) ([e300fa1](https://github.com/it-works-on-local-dev/skills/commit/e300fa1b735d4e16fa9137ce831c9f1a6f1a9a18))


### Bug Fixes

* merge in a separate call from the subject read, so a worktree session's guard allows it ([#50](https://github.com/it-works-on-local-dev/skills/issues/50)) ([5fdb387](https://github.com/it-works-on-local-dev/skills/commit/5fdb387efeb5e282def04e8a0e985b9da95c851b))

## [1.5.0](https://github.com/it-works-on-local-dev/skills/compare/v1.4.0...v1.5.0) (2026-11-06)


### Features

* give the text to type in a test step a Copy button ([#46](https://github.com/it-works-on-local-dev/skills/issues/46)) ([73795c5](https://github.com/it-works-on-local-dev/skills/commit/73795c5ddc6db12c8ddd54ebfbd1c746d55184a9))


### Bug Fixes

* pin the Claude review stub to v1 after the workflow's rename ([#47](https://github.com/it-works-on-local-dev/skills/issues/47)) ([c401127](https://github.com/it-works-on-local-dev/skills/commit/c401127eeeb563003d4515c9ff6c46821c35ba51))

## [1.4.0](https://github.com/it-works-on-local-dev/skills/compare/v1.3.0...v1.4.0) (2026-11-04)


### Features

* add plan-digest, side-quest and the adhd output style ([#35](https://github.com/it-works-on-local-dev/skills/issues/35)) ([5f93004](https://github.com/it-works-on-local-dev/skills/commit/5f93004afb80bb87785973c9fd222d481cc36d15))
* have /iwol:start do the work once its worktree is ready ([#37](https://github.com/it-works-on-local-dev/skills/issues/37)) ([89e3446](https://github.com/it-works-on-local-dev/skills/commit/89e34467dd9f3552aa3518b506c9cd42ea909796))
* have beads-decompose-plan run its decomposition at xhigh effort ([#41](https://github.com/it-works-on-local-dev/skills/issues/41)) ([6564013](https://github.com/it-works-on-local-dev/skills/commit/6564013b37a5eb0e8af6f0989cac856ec54f8ff4))
* have beads-implement dispatch through the Agent tool only ([#39](https://github.com/it-works-on-local-dev/skills/issues/39)) ([cf88227](https://github.com/it-works-on-local-dev/skills/commit/cf88227b5f6e97981e97c41dae498564e0bdb7b3))
* offer the next command in a block with a Copy button ([#45](https://github.com/it-works-on-local-dev/skills/issues/45)) ([75639b2](https://github.com/it-works-on-local-dev/skills/commit/75639b2d8285bb6532449a23cb882c4d17219ce8))


### Bug Fixes

* ask before fixing review findings, and recommend declining unlikely edge cases ([#44](https://github.com/it-works-on-local-dev/skills/issues/44)) ([47077ba](https://github.com/it-works-on-local-dev/skills/commit/47077ba7fd60887ca9689583795a9da73557347b))
* keep the desktop app's Auto-fix off on beads-pr and create-pr PRs ([#42](https://github.com/it-works-on-local-dev/skills/issues/42)) ([c76b4f8](https://github.com/it-works-on-local-dev/skills/commit/c76b4f8722b3523f140c2d5b9611c5998bfb8ad6))

## [1.3.0](https://github.com/it-works-on-local-dev/skills/compare/v1.2.1...v1.3.0) (2026-10-25)


### Features

* ask whether to proceed, defer or decline findings after 4 review rounds ([#25](https://github.com/it-works-on-local-dev/skills/issues/25)) ([8a5d830](https://github.com/it-works-on-local-dev/skills/commit/8a5d830688f7aa2271b2075356ce987c5e69cae0))
* have beads-pr apply a requested review model, effort or credential ([#22](https://github.com/it-works-on-local-dev/skills/issues/22)) ([d8f6286](https://github.com/it-works-on-local-dev/skills/commit/d8f62869685f561ba044f9590ef08c8ac577eb47))
* ship a one-bead wave's once-per-wave files on its bead PR ([#33](https://github.com/it-works-on-local-dev/skills/issues/33)) ([e9bdf58](https://github.com/it-works-on-local-dev/skills/commit/e9bdf58b27d888231d10ff596303aae35b45c48d))


### Bug Fixes

* give create-pr and beads-pr the same thread replies and squash commits ([#26](https://github.com/it-works-on-local-dev/skills/issues/26)) ([39f9926](https://github.com/it-works-on-local-dev/skills/commit/39f9926f39b6166c0a322582079e5c8945b08ac9))
* have beads-pr handle missing, flaky and stuck CI the way create-pr does ([#28](https://github.com/it-works-on-local-dev/skills/issues/28)) ([26d7a39](https://github.com/it-works-on-local-dev/skills/commit/26d7a3917385155f0c2c018ce08ebf26cebb07f2))
* have beads-pr handle partial, stalled and repeated reviews the way create-pr does ([#27](https://github.com/it-works-on-local-dev/skills/issues/27)) ([6946954](https://github.com/it-works-on-local-dev/skills/commit/69469543b15e9c509db1d05ac195528c277e44bd))
* have beads-pr name the PR that broke main instead of offering a re-run ([#31](https://github.com/it-works-on-local-dev/skills/issues/31)) ([a4a0ede](https://github.com/it-works-on-local-dev/skills/commit/a4a0edec773b2e47c128cda412971b33cc3e8294))
* have beads-pr pick the CI run on main that covers the whole wave ([#29](https://github.com/it-works-on-local-dev/skills/issues/29)) ([73d90ea](https://github.com/it-works-on-local-dev/skills/commit/73d90ea171f362ee3878af9dadb1a6b38cb46586))
* have beads-pr triage name the PR that broke main instead of re-running its check ([#32](https://github.com/it-works-on-local-dev/skills/issues/32)) ([a89122d](https://github.com/it-works-on-local-dev/skills/commit/a89122d2bb69d38e8c93ef445b67bf3efc50f9a4))
* have setup list the Contents permission for the review app ([#23](https://github.com/it-works-on-local-dev/skills/issues/23)) ([6a562b3](https://github.com/it-works-on-local-dev/skills/commit/6a562b3c0540c38ff1141adb10d44d05a1118e17))
* say a PR description's /review line also picks the first review's credential ([#20](https://github.com/it-works-on-local-dev/skills/issues/20)) ([7e64b46](https://github.com/it-works-on-local-dev/skills/commit/7e64b46cc3206bbe4a97cfcda002465d0234daa1))
* say where a failed Claude review's reason shows ([#24](https://github.com/it-works-on-local-dev/skills/issues/24)) ([1b48193](https://github.com/it-works-on-local-dev/skills/commit/1b481934ab13b5f998255e48fc309d7d5814fa2c))
* stop /iwol:start renaming the session ([#30](https://github.com/it-works-on-local-dev/skills/issues/30)) ([f9f1e56](https://github.com/it-works-on-local-dev/skills/commit/f9f1e5679c3a0185a6ee50334be57b99e0a40cd6))

## [1.2.1](https://github.com/it-works-on-local-dev/skills/compare/v1.2.0...v1.2.1) (2026-10-23)


### Bug Fixes

* say how a requested review's failed runner pick shows ([#17](https://github.com/it-works-on-local-dev/skills/issues/17)) ([9363128](https://github.com/it-works-on-local-dev/skills/commit/9363128c6fae4b4a50f9db207606fbb88a24103c))

## [1.2.0](https://github.com/it-works-on-local-dev/skills/compare/v1.1.0...v1.2.0) (2026-10-22)


### Features

* have setup ask which Claude credential the review stub passes ([#14](https://github.com/it-works-on-local-dev/skills/issues/14)) ([164a8af](https://github.com/it-works-on-local-dev/skills/commit/164a8afce2dd8834756d22a11031a4b43569d523))

## [1.1.0](https://github.com/it-works-on-local-dev/skills/compare/v1.0.0...v1.1.0) (2026-10-22)


### Features

* ship once-per-wave generated files in one refresh PR per wave ([#13](https://github.com/it-works-on-local-dev/skills/issues/13)) ([d70cc29](https://github.com/it-works-on-local-dev/skills/commit/d70cc298afa5e8c00c3ff877ce4dcabbb204b78f))


### Bug Fixes

* have setup write a picker job that starts only when a review might follow ([#11](https://github.com/it-works-on-local-dev/skills/issues/11)) ([efd1d4f](https://github.com/it-works-on-local-dev/skills/commit/efd1d4f99346be955e60a440ffa8bb2297418829))

## 1.0.0 (2026-10-22)


### Features

* let create-release run without a deploy workflow or a production version URL ([#4](https://github.com/it-works-on-local-dev/skills/issues/4)) ([84997c3](https://github.com/it-works-on-local-dev/skills/commit/84997c317da57b67a9cc7ad20be54bdc607b2983))
* make setup ask which reviewer the repository uses and write the public review stub ([#2](https://github.com/it-works-on-local-dev/skills/issues/2)) ([13d393d](https://github.com/it-works-on-local-dev/skills/commit/13d393dea1bf0ccdf77f231ec1a67dbeeccb6a37))
* update the config template for the public review workflow, self-hosted CI and releases without a deploy ([#3](https://github.com/it-works-on-local-dev/skills/issues/3)) ([dbcbed4](https://github.com/it-works-on-local-dev/skills/commit/dbcbed4fb3a6fd8df5ee25261d2e6d861908148c))
