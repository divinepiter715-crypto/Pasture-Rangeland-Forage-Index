# Pasture-Rangeland-Forage-Index

## Overview

The Pasture-Rangeland-Forage-Index is a parametric insurance system for forage shortfalls using vegetation condition metrics. This smart contract platform provides automated coverage for ranchers and pastoralists when vegetation conditions fall below critical thresholds, ensuring financial protection during periods of forage scarcity.

## Description

This system leverages satellite-based vegetation monitoring (NDVI - Normalized Difference Vegetation Index) to trigger parametric payouts when forage availability drops below predefined levels. By combining satellite data with regional grazing patterns, the platform provides objective, transparent, and automated insurance coverage for livestock forage needs.

## Key Features

- **Satellite-Based Monitoring**: Utilizes NDVI anomalies to assess vegetation health
- **Cloud-Gap Filling**: Advanced algorithms to handle missing satellite data due to cloud cover
- **Seasonal Calibration**: Adjusts for regional forage demand patterns throughout the year
- **Automated Payouts**: Triggers payments based on NDVI percentile thresholds and duration
- **Transparent Coverage**: All parameters and payout conditions are on-chain and auditable

## Smart Contracts

### 1. ndvi-oracle
**Description**: Satellite NDVI anomalies with cloud-gap filling

This contract manages the ingestion, validation, and storage of satellite-derived NDVI data. It includes sophisticated cloud-gap filling algorithms to ensure continuous coverage even when satellite imagery is partially obscured.

**Key Functions**:
- Submit NDVI readings with timestamp and location
- Validate data quality and consistency
- Apply cloud-gap filling interpolation
- Calculate vegetation anomalies compared to historical baselines
- Provide data feeds for downstream contracts

### 2. grazing-calendars
**Description**: Seasonal windows for regional forage demand

This contract maintains regional grazing calendars that define critical forage periods throughout the year. It accounts for seasonal variations in livestock demand, migration patterns, and traditional land use practices.

**Key Functions**:
- Define regional grazing seasons and critical periods
- Register forage demand coefficients by region and time
- Track seasonal baseline vegetation requirements
- Provide temporal context for NDVI assessments
- Enable region-specific policy customization

### 3. forage-deficit-payouts
**Description**: Payouts by NDVI percentile and duration

This contract implements the core parametric insurance logic, calculating and executing payouts when NDVI readings indicate sustained forage deficits. It combines data from the NDVI oracle and grazing calendars to determine coverage triggers.

**Key Functions**:
- Register insurance policies with coverage parameters
- Monitor NDVI against policy thresholds
- Calculate deficit severity using percentile rankings
- Track deficit duration for graduated payouts
- Execute automated claims and fund disbursement
- Maintain policy lifecycle (active, triggered, expired)

## Use Cases

1. **Livestock Ranchers**: Protect against income loss when pasture quality declines
2. **Pastoral Communities**: Maintain food security during drought conditions
3. **Agricultural Cooperatives**: Provide member insurance services
4. **Development Organizations**: Support climate adaptation programs
5. **Reinsurance Markets**: Create parametric risk transfer instruments

## Technical Architecture

The system operates as three independent smart contracts that together provide comprehensive parametric forage insurance:

```
┌─────────────────┐
│  ndvi-oracle    │ ──> Satellite data ingestion & processing
└─────────────────┘
         │
         ├─────────────────┐
         │                 │
         ▼                 ▼
┌─────────────────┐  ┌──────────────────────┐
│grazing-calendars│  │forage-deficit-payouts│
└─────────────────┘  └──────────────────────┘
         │                      │
         └──────────────────────┘
                  │
                  ▼
           Policy Execution
```

## Data Flow

1. **Data Ingestion**: NDVI oracle receives satellite imagery data
2. **Quality Control**: Cloud-gap filling and anomaly detection
3. **Seasonal Context**: Grazing calendar provides regional temporal weighting
4. **Threshold Monitoring**: Payout contract evaluates against policy triggers
5. **Automated Settlement**: Smart contract executes payouts when conditions are met

## Getting Started

### Prerequisites

- Clarinet CLI installed
- Stacks wallet for contract deployment
- Access to NDVI data feed (satellite imagery provider)

### Installation

```bash
# Clone the repository
git clone https://github.com/divinepiter715-crypto/Pasture-Rangeland-Forage-Index.git

# Navigate to project directory
cd Pasture-Rangeland-Forage-Index

# Verify contract syntax
clarinet check

# Run tests
clarinet test
```

### Deployment

```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## Configuration

The system supports customization for different regions and livestock types:

- **NDVI Thresholds**: Define percentile cutoffs for deficit triggers
- **Deficit Duration**: Set minimum consecutive days below threshold
- **Payout Structure**: Configure graduated payment scales
- **Regional Parameters**: Adjust seasonal calendars and baseline values
- **Coverage Limits**: Set maximum payout caps per policy

## Benefits

- **Objective Triggers**: Eliminates subjective claims assessment
- **Rapid Payouts**: Automated execution upon trigger conditions
- **Low Overhead**: Minimal administrative costs
- **Transparent Terms**: All conditions visible on blockchain
- **Scalable Coverage**: Can serve large geographic areas efficiently
- **Climate Resilience**: Supports adaptation to changing precipitation patterns

## Contributing

We welcome contributions to improve the Pasture-Rangeland-Forage-Index system. Please submit pull requests or open issues for bugs and feature requests.

## License

MIT License

## Contact

For questions or support, please open an issue on GitHub.

## Acknowledgments

This project builds on advances in parametric insurance, remote sensing technology, and blockchain-based smart contracts to address food security challenges in ranching and pastoral communities worldwide.
