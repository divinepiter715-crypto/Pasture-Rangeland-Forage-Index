## Overview

This PR introduces three core smart contracts for the Pasture-Rangeland-Forage-Index parametric insurance system. The contracts enable automated forage deficit coverage for ranchers and pastoralists based on satellite vegetation monitoring.

## Contracts Added

### 1. `ndvi-oracle.clar` (267 lines)

Manages satellite-derived NDVI (Normalized Difference Vegetation Index) data with advanced features:

- **Data Ingestion**: Validates and stores NDVI readings with timestamp and location metadata
- **Cloud-Gap Filling**: Interpolates missing data due to cloud cover using adjacent readings
- **Baseline Calculation**: Maintains historical NDVI averages by day-of-year for anomaly detection
- **Access Control**: Owner-managed operator list for authorized data submission
- **Anomaly Detection**: Compares current readings against seasonal baselines

**Key Functions**:
- `submit-ndvi-reading`: Store validated NDVI observations
- `fill-cloud-gap`: Interpolate missing data points
- `calculate-ndvi-anomaly`: Compute vegetation anomalies

### 2. `grazing-calendars.clar` (333 lines)

Maintains regional grazing calendars and forage demand profiles:

- **Regional Management**: Track multiple regions with climate zones and livestock types
- **Monthly Demand Coefficients**: Define seasonal forage requirements by month
- **Grazing Seasons**: Specify seasonal windows with peak demand periods
- **Critical Periods**: Identify high-risk timeframes requiring elevated coverage
- **Historical Data**: Record past forage conditions and livestock losses

**Key Functions**:
- `register-region`: Add new geographic regions
- `set-monthly-demand`: Configure seasonal forage needs
- `define-grazing-season`: Establish grazing windows
- `define-critical-period`: Mark high-risk periods

### 3. `forage-deficit-payouts.clar` (344 lines)

Implements the core parametric insurance logic:

- **Policy Creation**: Ranchers create policies with custom coverage parameters
- **Deficit Tracking**: Monitor consecutive days below NDVI thresholds
- **Tiered Payouts**: Three payout tiers based on deficit duration (7, 14, 21+ days)
- **Automated Claims**: Trigger and process payouts when conditions are met
- **Premium Pooling**: Track premiums and payouts by region with loss ratios

**Key Functions**:
- `create-policy`: Establish insurance coverage
- `record-deficit`: Track daily NDVI deficits
- `trigger-policy`: Activate claim when thresholds exceeded
- `process-claim`: Calculate and execute payouts

## Technical Implementation

### Data Structures

All contracts use efficient Clarity data maps for storage:
- Location-based indexing for NDVI readings
- Region-specific demand profiles
- Policy lifecycle tracking with status management

### Security Features

- Owner-only administrative functions
- Authorized operator lists for data submission
- Input validation on all public functions
- Safe math operations to prevent overflow

### Parametric Logic

The system eliminates subjective claims assessment:
1. Satellite provides objective NDVI measurements
2. Regional calendars define context-specific thresholds
3. Smart contracts automatically execute payouts when criteria met

## Testing Considerations

The contracts are designed for comprehensive testing:
- Unit tests for each public function
- Integration tests across contract interactions
- Edge case handling (cloud gaps, boundary dates, etc.)
- Access control verification

## Deployment Notes

- Contracts are independent with no cross-contract calls
- Deploy in any order
- Configure operators and regions post-deployment
- Fund payout contract before activating policies

## Benefits

- **Transparency**: All parameters and logic on-chain
- **Speed**: Automated payout execution
- **Objectivity**: Satellite data eliminates disputes
- **Scalability**: Supports multiple regions simultaneously
- **Flexibility**: Customizable parameters per policy

## Future Enhancements

Potential improvements for future iterations:
- Multi-index support (temperature, precipitation)
- Dynamic premium pricing based on risk models
- Reinsurance pool integration
- Mobile-friendly policy management interface

---

**Contract Line Counts**:
- ndvi-oracle: 267 lines
- grazing-calendars: 333 lines  
- forage-deficit-payouts: 344 lines
- **Total**: 944 lines of Clarity code
