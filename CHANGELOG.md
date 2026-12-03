# Changelog

## 1.6.0 - 2026-12-03

### New

- An album or playlist that ends continues into its own mix, like on YouTube Music
- The queue shows what it is playing from
- Playing a top song on an artist page queues the artist's full top songs

### Fixes

- Radios and queues no longer drop most of their songs when signed in

## 1.5.0 - 2026-12-01

### New

- "Play all" works on Home shelves like "Song mixes" and "Your daily discover"
- Artist pages show the "Top songs" title with a "Show all" button for the full list
- The playing song shows a speaker on its artwork in every list
- Only album tracks are numbered

### Fixes

- "More" on "From your library" opens the Library tab
- An image shown at several sizes downloads once
- "Stats for Nerds" appears once in the menu bar

## 1.4.0 - 2026-11-19

### New

- Search suggestions include artists, songs and albums, with the part you typed in bold
- Search runs when you press Return instead of while you type
- The top search result is a card with Play, Shuffle or Mix buttons and its top tracks
- Search results show explicit badges and track durations
- Track lists support keyboard focus, arrow keys, and Return to play
- Playback skips, playback errors, and failed history or playlist edits show as toasts
- VoiceOver labels for icon-only controls, and Reduce Motion is respected in lyrics, the immersive view and loading placeholders

### Fixes

- Search suggestions show up again
- Unplayable tracks are skipped with a notice, and the play button retries a failed track
- Artwork loads through the configured proxy
- A history removal that fails is rolled back instead of disappearing from the list
- Artwork uses less memory, and more of it stays cached between launches

## 1.3.0 - 2026-11-05

### New

- The app is available in English and French, with a Language setting that follows the macOS per-app language and a Relaunch button when a change needs one
- Stats for Nerds window with live stream and playback details
- The mute button remembers its state, and the transport block is narrower
- The like count comes from YouTube Music itself instead of the Return YouTube Dislike plugin

### Fixes

- The old track pauses when you skip, and a spinner shows while the next one buffers
- The artist line stays visible while a track loads

## 1.2.0 - 2026-10-16

### New

- Podcasts: playback speed, skip back 15 and forward 30 seconds, an episode Details tab, and show pages with episodes
- Dislike button that skips to the next track, and a Return YouTube Dislike plugin with like and dislike counts
- SponsorBlock plugin that skips non-music sections and sponsors
- "In Your Library" pages for artists, with sorting and Shuffle all
- Personal mix and other card shelves on profile pages
- Shelf headers show their avatar and label, such as your account on Listen again
- Tap a selected filter chip to deselect it
- Account menu links to your profile and opens Settings
- Choose single or double click to play tracks
- Linkable descriptions, audience and pronouns on artist pages, and a Mix button

### Fixes

- Premium accounts are detected from the membership page
- Scrolling vertically over a shelf scrolls the page
- The track title in the playback bar uses the spare width instead of cutting off early

## 1.1.0 - 2026-10-08

### New

- Collaborative playlists: turn on collaboration, share the invite link, and see up to three collaborator avatars
- Voting on your own playlists: choose who can vote, upvote or downvote tracks, and sort by Top voted
- Drag to reorder tracks in your own playlists
- Song credits from a track's context menu
- App Intents and Siri shortcuts for playback
- Handoff for the playing track
- Artist and owner bylines on album and playlist pages
- Reordered playback bar buttons, with a mic icon for lyrics

### Fixes

- Playback works signed out and on accounts without Premium, instead of stalling after a few seconds
- Tracks advance at the end instead of playing silence
- The loading indicator stays until audio starts
- The sign-in sheet closes from an X at the top
- Page names show in the toolbar, with the song as the window title
- Album tracks no longer list the album's name as their artist
- Library filter chips scroll with the content
- Save to library, subscribe, and download only appear where they apply

## 1.0.0 - 2026-10-07

First release of a native macOS client for YouTube Music.

### Playback

- Native playback with no external tools: stream resolution and signature decoding run inside the app
- Docked playback bar with shuffle, repeat, volume, like, and an always-visible progress bar
- Media keys and Control Center integration
- Crossfade between tracks, with the next track preloaded so it starts faster
- Autoplay: continues with a radio mix when the queue runs out
- Radio and artist mixes ("Start radio", "Shuffle" on artist pages)
- 10-band graphic equalizer with presets
- Volume normalization
- Restores the queue and playback position on launch
- Plays are reported to your YouTube Music watch history, attributed to their playlist

### Browse

- Home feed with filter chips and infinite scroll
- Search with suggestions
- Explore, with charts shown as ranked rows and trend arrows
- Album, artist, playlist, channel, and feed pages with immersive tinted headers and artist banners
- Context menus on tracks and cards: play, play next, add to queue, start radio, like, add to playlist, share

### Library

- Sign in with your Google account; credentials are stored in the Keychain
- Library with server-provided filter chips, also listed in the sidebar
- Liked songs, listening history (with per-item removal), and uploads
- Upload and delete your own music files
- Create, rename, and delete playlists; add and remove tracks
- Playlist search, filter chips, and sort order
- Save playlists and subscribe to artists

### Now playing

- Inspector panel with Queue, Lyrics, Related, and Comments tabs
- Queue editing
- Timed lyrics from YouTube Music, LRCLIB, and Musixmatch, with word-level sync where available
- Related tracks and an on-device "About this song" insight
- Immersive visualizers, spectrum analyzer, and an ambient background tinted from the cover art

### Plugins

- Discord Rich Presence with links, display type, and automatic reconnect
- Track change notifications
- Last.fm scrobbling with your own API credentials
- Downloader for tracks, albums, and playlists

### App

- Native Settings window (General, Playback, Equalizer, Plugins, Storage)
- Proxy support for API requests and the audio stream
- Open at login
- Automatic updates via Sparkle
- Storage tab showing cache size, with a button to clear it
- Menu-bar commands and keyboard shortcuts
- Light and dark mode
- Crash reporting
