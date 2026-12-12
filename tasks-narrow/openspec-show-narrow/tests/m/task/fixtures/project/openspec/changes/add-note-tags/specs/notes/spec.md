## ADDED Requirements
### Requirement: Tag a note
The system SHALL let the owner add up to 10 tags to a note.

#### Scenario: Add a tag
- **WHEN** the owner adds the tag "home" to a note
- **THEN** the note shows the tag "home"

### Requirement: Filter by tag
The note list SHALL show only notes with a given tag when a tag filter is set.

#### Scenario: Filter
- **GIVEN** two notes, one tagged "home"
- **WHEN** the user filters by "home"
- **THEN** only the tagged note is listed
