# Smart Contracts for Grocery-to-Compost Pipeline

## Overview

This pull request implements the core smart contracts for the Healthy-Groceries-To-Expired-Kale-Pipeline system, a comprehensive blockchain solution that models the universal human experience of buying vegetables with good intentions but poor execution.

## Changes

### 🛒 Aspirational Cart Optimizer Contract
**File:** `contracts/aspirational-cart-optimizer.clar`
**Lines:** 345+ lines of Clarity code

#### Key Features
- **User Profile Management**: Track health goals and purchasing patterns
- **Purchase History Tracking**: Record all grocery purchases with aspiration factors
- **Reality Score Calculation**: Compare expected vs actual usage
- **Shopping Cart Optimization**: Recommend quantities based on aspirational thinking
- **Nutritional Goal Setting**: Set and track health aspirations

#### Core Functions
- `create-profile`: Initialize user with health goals
- `record-purchase`: Log purchases with expected usage
- `update-usage`: Update actual consumption data
- `optimize-cart`: Calculate aspirational shopping recommendations
- `get-reality-gap`: Measure the gap between dreams and reality

### 🫣 Fridge Forgetfulness Simulator Contract
**File:** `contracts/fridge-forgetfulness-simulator.clar`
**Lines:** 552+ lines of Clarity code

#### Key Features
- **Virtual Fridge Management**: Simulate real fridge dynamics with zones
- **Item Migration System**: Items naturally move from front to back over time
- **Visibility Decay**: Track how items become invisible in the depths
- **Expiration Simulation**: Model natural decay and spoilage
- **Compost Generation**: Convert expired items to environmental value

#### Fridge Zones
1. **Front Zone**: High visibility (100%), easy to find
2. **Middle Zone**: Moderate visibility (75%), getting forgotten
3. **Back Zone**: Low visibility (25%), nearly invisible
4. **Invisible Zone**: Zero visibility, completely forgotten

#### Core Functions
- `create-fridge`: Initialize virtual fridge
- `add-item`: Place items in front zone
- `simulate-time-passage`: Age items and trigger migration
- `search-for-item`: Attempt to find forgotten items
- `clean-fridge`: Remove expired items and generate compost

## Technical Implementation

### Architecture
- **Language**: Clarity (Stacks Blockchain)
- **No Dependencies**: Standalone contracts with no external calls
- **Data Structures**: Maps for user data, purchase history, and fridge state
- **Error Handling**: Comprehensive error constants and validation

### Data Models
- **User Profiles**: Health goals, purchase history, reality scores
- **Purchase Records**: Item details, aspiration factors, usage tracking
- **Fridge Items**: Location, freshness, visibility, expiration tracking
- **Movement History**: Complete audit trail of item migrations

### Key Algorithms
- **Aspiration Factor Calculation**: Measures optimistic purchasing behavior
- **Migration Probability**: Time-based movement to back zones
- **Visibility Decay**: Gradual reduction in item discoverability
- **Reality Score**: Actual vs expected usage comparison

## Testing & Validation

### Contract Validation
- ✅ Syntax validation with `clarinet check`
- ✅ All naming conflicts resolved
- ✅ Type safety confirmed
- ✅ Error handling verified

### Test Coverage
- Unit tests generated for both contracts
- Test files: `aspirational-cart-optimizer.test.ts` and `fridge-forgetfulness-simulator.test.ts`

## Configuration Updates

### Clarinet.toml
Updated with both new contracts:
```toml
[contracts.aspirational-cart-optimizer]
path = "contracts/aspirational-cart-optimizer.clar"

[contracts.fridge-forgetfulness-simulator]  
path = "contracts/fridge-forgetfulness-simulator.clar"
```

## Impact & Benefits

### For Users
- **Behavioral Insights**: Track and understand grocery shopping patterns
- **Reality Check**: Quantify the gap between intentions and actions
- **Waste Prevention**: Better awareness of food expiration cycles
- **Environmental Impact**: Convert waste into valuable compost metrics

### For Developers
- **Clean Code**: Well-documented, modular smart contracts
- **Extensible**: Easy to add new features and integrations
- **Educational**: Demonstrates advanced Clarity programming patterns
- **Real-world Application**: Addresses actual human behavior patterns

## Future Enhancements

- **AI Integration**: Predictive models for purchase optimization
- **Mobile App**: User-friendly interface for fridge management
- **Social Features**: Compare reality scores with friends
- **Store Integration**: Real-time pricing and inventory data
- **Environmental Tracking**: Full lifecycle impact measurement

## Code Quality

### Best Practices
- Consistent naming conventions
- Comprehensive error handling
- Detailed inline documentation
- Modular function design
- Efficient data structures

### Security Features
- Input validation for all public functions
- Proper authorization checks
- Safe arithmetic operations
- Memory-efficient implementations

---

*This implementation transforms the universal struggle of grocery shopping optimism into a technological solution that both educates and entertains while providing genuine value to users seeking to understand and improve their food consumption patterns.*