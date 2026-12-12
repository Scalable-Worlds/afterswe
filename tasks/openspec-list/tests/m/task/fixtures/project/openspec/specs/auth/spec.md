# auth Specification

## Purpose
Lets people sign in to the notes app with an email address and a password, and keeps them signed in.

## Requirements
### Requirement: Sign in
The system SHALL let a registered user sign in with email and password.

#### Scenario: Correct password
- **WHEN** a user enters a registered email and the correct password
- **THEN** the user is signed in and sees the note list

#### Scenario: Wrong password
- **WHEN** a user enters a wrong password
- **THEN** the system shows "Email or password is wrong" and the user stays signed out

### Requirement: Session lifetime
A session MUST expire 30 days after the last sign-in.

#### Scenario: Expired session
- **GIVEN** a user signed in 31 days ago
- **WHEN** the user opens the app
- **THEN** the sign-in page is shown

### Requirement: Sign out
The system SHALL let a signed-in user sign out from the menu.

#### Scenario: Sign out from the menu
- **WHEN** a signed-in user picks "Sign out"
- **THEN** the session ends and the sign-in page is shown
