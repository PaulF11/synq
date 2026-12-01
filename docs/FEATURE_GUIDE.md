# SYNQ feature guide

SYNQ is a Flutter app backed by the Express API and MySQL. The retained
`supabase/` migration is legacy reference material; the app's live services use
the Express routes under `/api`.

## Account and profile

Students can view their name, email, username, program, student ID, and profile
photo, edit supported profile fields, change their password, and log out with
confirmation. Live profile fields use `/api/profile/me`; password changes use
the authenticated `/api/profile/password` route. Demo profile fields and
photos are stored on the current device. In live mode, profile photos are also
device-local because the backend does not provide image upload.

## Interactive quizzes

The live quiz library supports published quizzes, student-owned drafts and
editing, quiz attempts, server-side scoring, and progress/leaderboard updates.
Demo mode provides sample quizzes and a non-persistent preview; it does not
record scores.

## Peer discussions

Live students can post and edit questions, answer, edit/delete their own
answers, vote, accept an answer on their own question, and delete their own
questions. Demo questions can be added locally for the current session; live
answers and votes require the backend.

## Shared study materials

Live students can upload supported files, browse, download, and delete their
own uploads. Demo mode displays sample records only; file operations require
the backend.

## Friends and QR connections

Friend requests are initiated only by scanning a SYNQ QR code. Students can
review and respond to requests, view friends, and remove a friend. The app does
not offer public student search or use leaderboard entries as friend
suggestions.

## Student progress

Live progress is calculated from recorded quiz attempts. Demo mode does not
create progress records.

## Global leaderboard

Every authenticated student can view the global points ranking, regardless of
friend status. Quiz attempts award points. The leaderboard is not a friend
discovery surface.

## Notifications

Live students can view recipient-scoped notifications and mark them as read.
The API currently creates notifications for friend requests, accepted friend
requests, and discussion answers. Demo mode has no server notifications.

## Offline behavior

Demo mode remains available without the backend and is labeled as demo data.
Server-backed actions report failures rather than presenting them as saved.
Live MySQL, camera permissions/scanning on physical devices, and production
email delivery for password recovery require separate environment setup and
have not been verified by the local widget tests.
