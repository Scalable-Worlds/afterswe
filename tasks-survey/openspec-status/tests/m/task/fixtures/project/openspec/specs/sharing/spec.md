# sharing Specification

## Purpose
Share notes.

## Requirements
### Requirement: Share link
The system SHALL create a read-only link for a note when the owner asks for one.

#### Scenario: Create link
- **WHEN** the owner picks "Share"

### Requirement: Link expiry
Links expire after seven days.

#### Scenario: Old link
- **WHEN** someone opens a link created eight days ago
- **THEN** the page says the link has expired

### Requirement: Revoke link

#### Scenario: Revoke
- **WHEN** the owner revokes a link
- **THEN** the link stops working

### Requirement: Shared view
The system SHALL show a shared note in a read-only page that has the note title, the note body, the name of the owner, the date of the last edit, a button to copy the text, a button to print the note, a notice that the page is read-only, a link back to the home page of the app, and a small footer with the terms of use and the privacy notice, and the page SHALL work on phones, tablets and desktop browsers, with and without JavaScript, in all supported languages, and in both the light and the dark theme of the app.
