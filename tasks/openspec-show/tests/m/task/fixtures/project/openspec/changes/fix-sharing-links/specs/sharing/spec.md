## ADDED Requirements
### Requirement: Link password
Owners can protect a link with a password.

#### Scenario: Password asked
- **WHEN** someone opens a protected link
- **THEN** a password field is shown

### Requirement: Link audit
The system SHALL record every open of a shared link.

### Requirement: Link audit
The system SHALL record every open of a shared link with the time.

#### Scenario: Audit entry
- **WHEN** someone opens a link
- **THEN** an audit entry is written

## MODIFIED Requirements
### Requirement: Link expiry
Links SHALL expire after fourteen days.

#### Scenario: Old link
- **WHEN** someone opens a link created fifteen days ago
- **THEN** the page says the link has expired

## REMOVED Requirements
### Requirement: Link expiry
**Reason**: replaced
**Migration**: none

## RENAMED Requirements
- FROM: `### Requirement: Share link`
