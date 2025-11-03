## Overview

This PR introduces the core smart contract infrastructure for the Regret-Compression-Codec system, a blockchain-based solution that transforms past mistakes into valuable insights through memory deduplication and predictive reframing.

## Changes

### Smart Contracts Added

#### 1. **memory-deduplication-layer.clar** (296 lines)
A contract that detects near-duplicate bad decisions and consolidates references to prevent redundant storage while maintaining data integrity.

**Key Features:**
- Pattern-based memory registration and deduplication
- Content hash mapping for quick lookups
- Category-based organization and statistics
- User memory tracking and counting
- Configurable similarity thresholds
- Pattern lifecycle management

**Core Functions:**
- `register-memory`: Records new experiences with automatic pattern detection
- `link-to-pattern`: Manually associates memories with existing patterns
- `update-threshold`: Adjusts deduplication sensitivity
- `get-memory`, `get-pattern`: Query operations
- `calculate-similarity`: Approximates pattern matching

#### 2. **insight-latency-optimizer.clar** (397 lines)
A contract that reduces time-to-lesson through predictive reframing, accelerating the transformation of raw experiences into actionable wisdom.

**Key Features:**
- Insight generation with quality scoring
- Reframing operations to shift perspectives
- Community-driven validation mechanism
- Category performance metrics
- Processing time optimization
- User reputation tracking

**Core Functions:**
- `generate-insight`: Creates insights from source experiences
- `apply-reframe`: Transforms perspectives to reduce insight latency
- `validate-insight`: Enables peer validation (requires 3+ validators)
- `update-optimization-factor`: Adjusts processing efficiency
- `estimate-processing-time`: Predicts time requirements
- `calculate-quality-tier`: Categorizes insight quality levels

### Data Architecture

**Memory Deduplication Layer:**
- Memories map: Stores individual experiences with timestamps and categorization
- Patterns map: Consolidates similar decision patterns
- Hash-to-memory index: Enables O(1) lookups
- User and category statistics: Aggregated metrics

**Insight Latency Optimizer:**
- Insights map: Records generated insights with quality scores
- Reframes map: Tracks perspective transformations
- Validators map: Manages community validation
- Category metrics: Performance analytics per category

### Technical Details

- **Language**: Clarity 2.0
- **Total Lines of Code**: 693 (contracts only)
- **Error Handling**: Comprehensive with specific error codes
- **Data Types**: Uses buffers, strings (ASCII/UTF-8), uints, principals
- **Security**: Ownership verification, authorization checks, input validation

### Testing Configuration

- TypeScript test files generated for both contracts
- Vitest configuration included
- Ready for unit testing with Clarinet SDK

## Benefits

1. **Efficiency**: Eliminates redundant storage of similar regrets
2. **Scalability**: Hash-based indexing for fast pattern matching
3. **Privacy**: On-chain storage with principal-based ownership
4. **Transparency**: Immutable record of all transformations
5. **Community-Driven**: Peer validation ensures insight quality
6. **Analytics**: Built-in metrics for personal and categorical analysis

## Quality Assurance

✅ Contracts pass `clarinet check` with zero errors  
✅ Proper Clarity syntax and type safety  
✅ Read-only functions for gas-free queries  
✅ Authorization guards on sensitive operations  
✅ Configurable parameters for flexibility  

## Usage Examples

### Registering a Memory
```clarity
(contract-call? .memory-deduplication-layer register-memory
  0x1234... ;; content-hash
  "career" ;; category
  u7 ;; severity (1-10)
)
```

### Generating an Insight
```clarity
(contract-call? .insight-latency-optimizer generate-insight
  0x5678... ;; source-hash
  u\"Realized I should have asked for help earlier\" ;; insight-text
  \"teamwork\" ;; category
  u150 ;; processing-time
)
```

### Applying a Reframe
```clarity
(contract-call? .insight-latency-optimizer apply-reframe
  u1 ;; insight-id
  u\"I failed because I was incompetent\" ;; original
  u\"I learned what skills I need to develop\" ;; reframed
  \"growth-mindset\" ;; reframe-type
)
```

## Future Enhancements

- Advanced pattern matching algorithms
- Cross-contract integration between deduplication and insights
- Machine learning-assisted quality scoring
- Insight marketplace for sharing wisdom
- Time-series analytics for personal growth tracking

## Documentation

Complete README.md included with:
- System architecture overview
- Installation instructions
- Development workflow
- API documentation
- Use case descriptions

---

**Contract Validation Status**: ✅ All contracts validated and ready for deployment