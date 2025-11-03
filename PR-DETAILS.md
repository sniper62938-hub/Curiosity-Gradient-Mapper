## Summary

This PR introduces two core smart contracts that enable curiosity-driven exploration and learning optimization on the Stacks blockchain. The system helps users navigate complex information spaces by estimating local curiosity density and routing efforts to maintain optimal challenge levels.

## Contracts Implemented

### 1. Novelty Field Sampler (`novelty-field-sampler.clar`)

A comprehensive 268-line contract that tracks and analyzes curiosity patterns across different topics.

**Core Functionality:**
- Topic registration with novelty scoring
- Engagement tracking and density calculation
- Topic interconnection mapping
- User interest profiling

**Key Features:**
- Dynamic curiosity score updates by topic creators
- Weighted density calculation incorporating novelty, engagement, and time factors
- Connection strength tracking between related topics
- Configurable novelty thresholds for system-wide tuning

**Data Structures:**
- `topics`: Stores topic metadata, scores, and activity metrics
- `user-engagements`: Tracks individual user interactions per topic
- `topic-connections`: Maps relationships between topics
- `user-interests`: Maintains user exploration history and preferences

### 2. Flow State Router (`flow-state-router.clar`)

A sophisticated 342-line contract that manages learning routes and maintains users in optimal flow states.

**Core Functionality:**
- Learning route creation with difficulty levels
- User capacity assessment and tracking
- Flow session management with real-time scoring
- Adaptive difficulty adjustment

**Key Features:**
- Flow score calculation based on challenge-skill balance
- Session tracking with completion and success metrics
- Personalized route recommendations with difficulty modifiers
- Global flow average for system-wide optimization

**Data Structures:**
- `learning-routes`: Defines available learning paths with difficulty ratings
- `user-capacity`: Tracks user skill levels, focus duration, and fatigue
- `flow-sessions`: Records individual learning sessions with flow metrics
- `user-routes`: Maintains user-specific route statistics
- `route-adjustments`: Stores personalized difficulty modifications

## Technical Highlights

**Clean Clarity Implementation:**
- No cross-contract calls or trait usage
- Proper error handling with descriptive error codes
- Read-only functions for efficient data queries
- Safe arithmetic with overflow protection

**Smart Contract Patterns:**
- Counter-based ID generation for topics, routes, and sessions
- Principal-based access control
- Merge operations for efficient state updates
- Default values for optional data initialization

## Use Cases

1. **Educational platforms** can use these contracts to guide learners through personalized learning paths
2. **Research communities** can map knowledge domains and recommend accessible entry points
3. **Content platforms** can match users with appropriately challenging material
4. **Skill development** systems can track progress and maintain motivation through flow optimization

## Testing

Both contracts pass `clarinet check` validation with proper syntax and type safety. The contracts include comprehensive read-only functions for querying all relevant data.

## Configuration

**Environment:** Stacks Blockchain  
**Language:** Clarity  
**Total Lines:** 610 (268 + 342)  
**Contracts:** 2  
**Error Codes:** 12 unique error types

## Next Steps

- Write comprehensive unit tests
- Deploy to testnet for integration testing
- Build frontend interfaces for contract interaction
- Gather user feedback on flow score algorithms
