# notes Specification

## Purpose
Lets users write, edit and delete short text notes that are stored with their account.

## Requirements
### Requirement: Create note
The system SHALL let a signed-in user create a note with a title and a body.

#### Scenario: New note
- **WHEN** a user saves a note with title "Groceries"
- **THEN** the note appears at the top of the note list

### Requirement: Edit note
The system SHALL let the owner of a note change its title and body.

#### Scenario: Edit title
- **WHEN** the owner changes the title and saves
- **THEN** the list shows the new title

### Requirement: Delete note
The system SHALL move a deleted note to the trash for 30 days before it is removed.

#### Scenario: Delete and restore
- **GIVEN** a note in the trash
- **WHEN** the owner restores it within 30 days
- **THEN** the note is back in the note list
