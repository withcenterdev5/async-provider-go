# ROADMAP — async_provider_go

A living document that tracks what has been built, what is in progress,
and where the project is heading. Update this file with every meaningful
milestone.

---

## ✅ Phase 1 — Foundation (Completed)

> Goal: Stand up the project skeleton with Clean Architecture and a working
> posts feed backed by mock data.

- [x] Feature-First Clean Architecture folder structure (`domain`, `data`, `presentation`)
- [x] `Post` domain model with `id`, `title`, `body`, `userId`
- [x] `PostRepository` interface (domain contract)
- [x] `PostRepositoryImpl` — mock data source with simulated network delay
- [x] `PostService` — mock service with `fetchPosts()` and `fetchPostById()`
- [x] `PostState` sealed class — `Initial | Loading | Loaded | Error`
- [x] `PostProvider` — `ChangeNotifier` ViewModel with `loadPosts()`
- [x] `PostScreen` — passive view, `switch` expression against all 4 states
- [x] `PostCard` widget — renders title, userId avatar, chevron
- [x] `PostShimmerList` / `PostShimmerItem` — skeleton loader via `shimmer` package
- [x] Dependency injection via `MultiProvider` + `ProxyProvider` in `main.dart`

---

## ✅ Phase 2 — Routing (Completed)

> Goal: Replace `MaterialApp` with a production-grade `GoRouter` setup that
> supports persistent bottom navigation and deep linking.

- [x] `AppRoutes` + `AppRouteNames` constants — no magic strings anywhere
- [x] `GoRouter` with `StatefulShellRoute.indexedStack` for persistent nav
- [x] `ShellScaffold` with `NavigationBar` guard (crashes if < 2 destinations)
- [x] Posts list route — `/posts`
- [x] Posts detail route — `/posts/:id` (nested, bottom bar stays visible)
- [x] `MaterialApp` → `MaterialApp.router` in `main.dart`

---

## ✅ Phase 3 — Post Detail Feature (Completed)

> Goal: Wire the detail screen to real domain data with full state handling.

- [x] `body` field added to `Post` model
- [x] `getPostById(int id)` added to `PostRepository` contract
- [x] `fetchPostById()` implemented in `PostService`
- [x] `PostDetailState` sealed class — `Initial | Loading | Loaded | Error`
- [x] `loadPost(int id)` method added to `PostProvider`
- [x] `PostCard.onTap` navigates via `context.goNamed` with `pathParameters`
- [x] `PostDetailScreen` — `StatefulWidget`, fetches on `initState`, full
      `switch` expression covering all 4 detail states, retry button on error

---

## ✅ Phase 4 — UI Polish (Completed)

> Goal: Make the app feel production-ready visually before touching the backend.

- [x] Extract `AppTheme` into `lib/core/theme/app_theme.dart`
- [x] Wire up `google_fonts` (Inter) across the app via `AppTheme`
- [x] Add dark mode support via `ThemeMode` toggle in `ThemeProvider`
- [x] Standardise error widget into `lib/core/widgets/error_view.dart`
- [x] Add `SnackBar` feedback on error via provider listener in `PostScreen`
- [x] `PostShimmerList` now accepts `itemCount` — count matches real list length via `PostProvider.shimmerCount`
- [x] Shimmer colours adapt to light/dark theme
- [x] Replace `CircularProgressIndicator` in `PostDetailScreen` with `PostDetailShimmer`
- [x] `PostDetailShimmer` layout mirrors the actual detail screen (avatar, title, body lines)
- [x] `PostScreen` converted to `StatefulWidget` to support provider listener pattern
- [x] `ThemeProvider` injected in `main.dart`, consumed via `Consumer` in `MaterialApp.router`

---

## ✅ Phase 5 — Supabase Setup (Next Up)

> Goal: Initialise the Supabase client and wire environment config so every
> feature that follows can talk to a real backend.

- [x] Add `supabase_flutter` to `pubspec.yaml`
- [x] Create `lib/core/constants/app_constants.dart` — store Supabase URL & anon key via `--dart-define`
- [x] Initialise `Supabase.initialize()` in `main.dart` before `runApp`
- [x] Expose `Supabase.instance.client` via a `Provider` in `main.dart` so all features can inject it
- [x] Add `.env.example` and document `--dart-define` setup in README

---

## ✅ Phase 6 — Auth Feature

> Goal: Full sign-up / login / logout flow backed by Supabase Auth, with
> route protection and persistent session.

- [x] New feature folder: `lib/features/auth/`
- [x] `AppUser` domain model — wraps Supabase `User` without leaking the SDK into the domain
- [x] `AuthRepository` interface (domain contract)
- [x] `AuthService` — raw Supabase Auth calls (`signInWithPassword`, `signUp`, `signOut`, `onAuthStateChange`)
- [x] `AuthRepositoryImpl` — depends on `AuthService`, maps results to `AppUser`, handles errors
- [x] `AuthState` sealed class — `Initial | Loading | Authenticated | Unauthenticated | Error`
- [x] `AuthProvider` with `login()`, `signup()`, `logout()`, `checkSession()` methods
- [x] `LoginScreen` with email + password fields and button loading state via `CircularProgressIndicator`
- [x] `SignupScreen` with email + password + confirm password fields and button loading state
- [x] `GoRouter.redirect` guard — unauthenticated users redirected to `/login`
- [x] Listen to `supabase.auth.onAuthStateChange` stream in `AuthProvider`
- [x] `flutter_secure_storage` for session token persistence
- [x] Wire DI in `main.dart` — inject `SupabaseClient` → `AuthService` → `AuthRepositoryImpl` → `AuthProvider`
- [x] New `StatefulShellBranch` in `app_router.dart` for Profile tab
- [x] Uncomment Profile `NavigationDestination` in `ShellScaffold`
- [x] `ProfileScreen` — shows logged-in user info and a logout button with `showDialog` confirmation
---

## 🔜 Phase 6 Extension — Profile Management

> Goal: Full profile management — display name, avatar CRUD, and account deletion.
> Builds directly on top of the existing auth feature.

### Phase 6.1 — Supabase Infrastructure *(manual, dashboard)*

- [x] Create `profiles` table with RLS policies
- [x] Add auto-create trigger on `auth.users` insert
- [x] Create `avatars` storage bucket (public) with RLS — upload, update, delete scoped to `auth.uid()`
- [x] Create `delete_account` Edge Function — deletes `avatars/{userId}/` folder → deletes auth user → cascade handles `profiles` row

### Phase 6.2 — Domain Layer

- [x] `UserProfile` model — `id`, `displayName`, `avatarUrl` (nullable), `avatarVersion` (int, for cache busting), `fromJson()`
- [x] `ProfileRepository` interface:
  [x]`getProfile(String userId)` → `UserProfile`
  [x] `updateDisplayName(String userId, String name)` → `void`
  [x] `uploadAvatar(String userId, String ext, Uint8List bytes)` → `String` (public URL)
  [x] `removeAvatar(String userId)` → `void` *(delete from storage + null DB field)*
  [x] `deleteAccount(String userId)` → `void`

### Phase 6.3 — Data Layer

- [x] `ProfileService` — raw Supabase calls only:
  [x] `fetchProfile(String userId)`
  [x] `updateDisplayName(String userId, String name)`
  [x] `uploadAvatarBinary(String userId, String ext, Uint8List bytes)` → storage upload
  [x] `getPublicAvatarUrl(String userId, String ext)` → public URL
  [x] `deleteAvatarFile(String userId)` → storage delete
  [x] `updateAvatarUrl(String userId, String? url)` → DB update (nullable — `null` clears it)
  [x] `callDeleteAccount()` → Edge Function invocation
- [x] `ProfileRepositoryImpl`:
  [x] All catch blocks use `AppException`
  [x] Upload flow: upload binary → update DB → on DB failure, rollback via storage delete
  [x] Remove flow: delete storage file → null out `avatar_url` in DB

### Phase 6.4 — Packages & Permissions

- [x] Add `image_picker` to `pubspec.yaml`
- [x] Add `flutter_image_compress` to `pubspec.yaml`
- [x] Add `cached_network_image` to `pubspec.yaml`
- [x] Add `NSPhotoLibraryUsageDescription` + `NSCameraUsageDescription` to `ios/Runner/Info.plist`
- [x] Add `READ_EXTERNAL_STORAGE` / `READ_MEDIA_IMAGES` to `android/app/src/main/AndroidManifest.xml`

### Phase 6.5 — Presentation: State & Provider

- [ ] `ProfileState` sealed class:
  ```
  ProfileInitial
  ProfileLoading          ← initial fetch only
  ProfileError            ← initial fetch failure
  ProfileLoaded(
    profile,
    isUploadingAvatar,    ← avatar section only
    isSavingName,         ← name section only
    isDeletingAccount     ← full-screen block
  )
  ```
- [ ] `ProfileProvider` methods:
  - `loadProfile(String userId)` — called on init
  - `updateDisplayName(String userId, String name)` — validates: 2–50 chars, trimmed, not unchanged
  - `uploadAvatar(String userId, XFile file)` — validates type + 2MB max, compresses to 512×512, cache-busts URL after success
  - `removeAvatar(String userId)` — clears storage file + nulls DB field, resets to default icon
  - `deleteAccount(String userId)` — calls Edge Function, then triggers logout

### Phase 6.6 — Presentation: ProfileScreen

- [ ] Rewrite `ProfileScreen` as `StatefulWidget`
- [ ] **Avatar section:**
  - `CachedNetworkImage` inside `CircleAvatar` when `avatarUrl` is set; fallback icon when null
  - Local `XFile` preview shown immediately after pick — before any upload
  - `CircularProgressIndicator` overlaid on avatar during `isUploadingAvatar`
  - Tap avatar → bottom sheet with: **Choose from gallery**, **Take photo**, **Remove photo** (only shown if avatar exists)
- [ ] **Display name section:**
  - `TextFormField` pre-filled with current `displayName`
  - Save button with `CircularProgressIndicator` during `isSavingName`
  - Blocked if value is unchanged or invalid
- [ ] **Email row** — read-only
- [ ] **Logout button** — existing behaviour, unchanged
- [ ] **Delete account button** — `showDialog` requiring user to type `DELETE` to confirm

### Phase 6.7 — DI

- [ ] Wire `SupabaseClient → ProfileService → ProfileRepositoryImpl → ProfileProvider` in `main.dart`

---

## 🔜 Phase 7 — Migrate Posts to Supabase

> Goal: Replace the mock `PostService` with real Supabase database calls.
> Nothing above the data layer changes.

### Phase 7.1 — Supabase Infrastructure *(manual, dashboard)*

- [ ] Create `posts` table — `id` (bigint identity), `title`, `body`, `user_id` (UUID FK → `profiles`), `created_at`
- [ ] RLS — authenticated users can read all posts; users can only insert/update their own

### Phase 7.2 — Domain

- [ ] Update `Post` model — change `userId` from `int` → `String` (UUID), add `authorName: String`
- [ ] Add `Post.fromJson()` — parse nested `profiles(display_name)` from Supabase join response

### Phase 7.3 — Data

- [ ] Replace `PostService` mock with real `supabase.from('posts').select('*, profiles(display_name)')` calls
- [ ] Replace `fetchPostById()` mock with `.eq('id', id).single()` query
- [ ] Inject `SupabaseClient` into `PostService` via constructor
- [ ] Migrate `PostRepositoryImpl` catch blocks to `AppException` (parity with auth)

### Phase 7.4 — DI

- [ ] Pass `SupabaseClient` into `PostService` via `ProxyProvider` in `main.dart`

### Phase 7.5 — UI

- [ ] Update `PostCard` — display `post.authorName` + `CachedNetworkImage` avatar instead of userId number
- [ ] Update `PostDetailScreen` — show author name and avatar in detail view

---

## 🔜 Phase 8 — Testing

> Goal: Confidence to refactor and ship without regressions.

- [ ] Unit tests for `AuthProvider` — assert state transitions
- [ ] Unit tests for `PostProvider` — assert state transitions
- [ ] Unit tests for `PostRepositoryImpl` — mock the service
- [ ] Widget tests for `PostScreen` — test all 4 state renders
- [ ] Widget tests for `PostDetailScreen` — test all 4 detail states
- [ ] Widget tests for `LoginScreen` — form validation and error state
- [ ] Golden tests for `PostCard` and shimmer widgets
- [ ] Integration test for login → list → detail navigation flow

---

## Decisions & Notes

| Date | Decision |
|---|---|
| Phase 2 | `NavigationBar` requires ≥ 2 destinations — guarded with `showNav` bool in `ShellScaffold` |
| Phase 3 | Detail state kept inside `PostProvider` (not a separate provider) — one `ProxyProvider` covers the whole feature |
| Phase 3 | Backend strategy agreed: keep mock `PostService` for UI dev, swap only the service when backend is ready — nothing above the data layer changes |
| Phase 5 | Supabase client exposed as a `Provider<SupabaseClient>` in `main.dart` so auth and posts features both inject it cleanly without a service locator |
| Phase 6 | `AppUser` domain model wraps Supabase `User` — keeps the SDK out of the domain and presentation layers |
| Phase 6 | Avatar storage path convention: `avatars/{userId}/avatar.{ext}` — fixed filename enables overwrites without orphans; RLS policy scoped to `(storage.foldername(name))[1] = auth.uid()::text` |
| Phase 6 | `ProfileLoaded` carries per-action loading flags (`isUploadingAvatar`, `isSavingName`, `isDeletingAccount`) instead of a single `ProfileLoading` — keeps unrelated UI sections interactive during async operations |
| Phase 6 | Avatar upload uses 2-step commit: storage upload → DB update. On DB failure, storage file is deleted as rollback to prevent orphaned files |
| Phase 6 | Cache busting via `avatarVersion` int on `UserProfile` — appended as `?v={n}` query param so `CachedNetworkImage` re-fetches after upload without changing the storage path |
| Phase 6 | Account deletion requires server-side Edge Function — `admin.deleteUser()` needs service role key which must never be in the client |
| Phase 6 | `⚠️ OPEN DECISION` — collect display name on SignupScreen or default to email prefix via trigger? Affects Phase 6.1 trigger and Phase 6.6 layout |
