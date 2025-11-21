# Confidential Consensus Mechanism Smart Contract

## Overview

The Confidential Consensus Mechanism is a privacy-preserving decision-making smart contract implemented in Clarity for the Stacks blockchain. It enables anonymous participation in ballots using a cryptographic commitment-reveal scheme, ensuring that individual choices remain confidential during the decision-making process while providing verifiable results.

## Key Features

- **Privacy-Preserving**: Two-phase voting process (pledge and disclosure) prevents vote manipulation
- **Cryptographic Security**: Uses SHA-256 commitment hashes with salt for vote privacy
- **Participant Authorization**: Only registered participants can contribute to ballots
- **Transparent Results**: Final tallies are publicly verifiable after the disclosure phase
- **Time-Based Phases**: Block-height-based deadlines for structured decision-making
- **Multiple Choices**: Support for 2-10 options per ballot

## Architecture

### Three-Phase Process

1. **Registration & Pledge Phase**
   - Participants register for the ballot
   - Submit cryptographic commitments (hashes) of their choices
   - Commitments hide the actual choice until the disclosure phase

2. **Disclosure Phase**
   - Participants reveal their choices with the original salt value
   - Smart contract verifies the reveal matches the original commitment
   - Choice tallies are updated only after successful verification

3. **Termination Phase**
   - Ballot initiator closes the ballot after disclosure deadline
   - Final results are locked and immutable

### Security Model

**Commitment Hash Structure:**
```
hash = SHA256(choice-id + salt + participant-address)
```

This ensures:
- Choices cannot be changed after commitment
- Only the participant can reveal their own choice
- External observers cannot determine choices during pledge phase

## Data Structures

### Ballots
- Heading and detailed description
- Configurable pledge and disclosure timeframes
- Tracks total participant count
- Operational status flag

### Ballot Choices
- Up to 10 options per ballot
- Individual participant counts per choice
- Descriptive text for each option

### Participant Pledges
- Cryptographic commitment hash
- Disclosure status tracking
- Block height timestamp

### Participant Disclosures
- Revealed choice ID
- Disclosure block timestamp

## Core Functions

### Administrative Functions

**`create-ballot`**
- Creates a new ballot with custom timeframes
- Parameters: heading, details, choices list, pledge duration, disclosure duration
- Returns: New ballot ID

**`register-participant`**
- Registers a participant for a specific ballot
- Must be called before pledge phase ends
- One-time registration per ballot

### Participant Functions

**`pledge-participation`**
- Submit commitment hash during pledge phase
- Hash format: SHA256(choice-id + salt + tx-sender)
- Cannot be changed once submitted

**`disclose-participation`**
- Reveal actual choice during disclosure phase
- Requires original choice-id and salt
- Contract verifies hash matches commitment

### Query Functions

**`get-ballot`** - Retrieve ballot details
**`get-ballot-choice`** - Get choice description and count
**`get-pledge`** - View participant's commitment status
**`is-authorized`** - Check participant registration
**`is-pledge-phase`** - Check if pledge phase is active
**`is-disclosure-phase`** - Check if disclosure phase is active

### Control Functions

**`terminate-ballot`**
- Initiator closes ballot after disclosure deadline
- Locks final results

**`emergency-terminate-ballot`**
- Authority principal can force-close any ballot
- Emergency intervention mechanism

## Usage Example

### Creating a Ballot

```clarity
(contract-call? .confidential-consensus create-ballot
  "Q4 Budget Allocation"
  "Vote on quarterly budget distribution across departments"
  (list "Engineering 40%" "Marketing 30%" "Operations 20%" "Reserve 10%")
  u1440   ;; Pledge phase: ~10 days (144 blocks/day)
  u720)   ;; Disclosure phase: ~5 days
```

### Participant Workflow

1. **Register**
```clarity
(contract-call? .confidential-consensus register-participant u1)
```

2. **Generate Commitment**
```javascript
// Off-chain: Generate random salt and compute hash
const choiceId = 2;
const salt = randomBytes(32);
const hash = sha256(choiceId + salt + participantAddress);
```

3. **Pledge**
```clarity
(contract-call? .confidential-consensus pledge-participation u1 0x[hash])
```

4. **Disclose** (after pledge phase ends)
```clarity
(contract-call? .confidential-consensus disclose-participation u1 u2 0x[salt])
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-authority-required` | Only authority principal can perform action |
| u101 | `err-unauthorized-access` | Participant not authorized for ballot |
| u102 | `err-ballot-not-found` | Ballot ID does not exist |
| u103 | `err-ballot-terminated` | Ballot is no longer operational |
| u104 | `err-duplicate-participation` | Participant already pledged/disclosed |
| u105 | `err-invalid-choice` | Choice ID does not exist for ballot |
| u106 | `err-disclosure-phase-pending` | Disclosure phase has not started |
| u107 | `err-pledge-not-found` | No commitment found for participant |
| u108 | `err-disclosure-mismatch` | Revealed values don't match commitment |
| u109 | `err-ballot-ongoing` | Cannot close ballot before deadline |
| u110 | `err-duplicate-registration` | Participant already registered |
| u111 | `err-invalid-choices-quantity` | Must provide 2-10 choices |
| u112 | `err-invalid-timeframe` | Duration must be 1-99,999 blocks |
| u113 | `err-invalid-parameter` | Input validation failed |

## Security Considerations

### Attack Prevention

- **Front-running Protection**: Two-phase process prevents observing and copying others' choices
- **Commitment Binding**: SHA-256 ensures computational infeasibility of finding hash collisions
- **Replay Protection**: Participant address included in hash prevents commitment reuse
- **Time-lock Protection**: Block-based deadlines prevent premature or late submissions

### Limitations

- **Participation Privacy**: On-chain registration reveals who participated (not their choices)
- **Non-participation Visible**: Failed disclosures are detectable
- **No Vote Delegation**: Direct participation only
- **Finality**: Disclosed votes cannot be changed

## Best Practices

1. **Choose Appropriate Timeframes**: Allow sufficient time for all participants to register and pledge
2. **Generate Strong Salt**: Use cryptographically secure random values (32 bytes)
3. **Store Salt Securely**: Participants must retain salt values for disclosure phase
4. **Verify Phases**: Check phase status before attempting pledge or disclosure
5. **Handle Errors Gracefully**: Implement proper error handling for all edge cases

## Gas Optimization

- Ballot choices limited to 10 to control fold operation costs
- String lengths capped (100/200/500 characters) to manage storage
- Efficient map lookups for participant verification
- Single transaction per phase per participant

