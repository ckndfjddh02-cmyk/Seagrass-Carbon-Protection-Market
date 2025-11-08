# Seagrass Carbon Protection Market

## Overview

The Seagrass Carbon Protection Market is an innovative blockchain-based system for measuring, reporting, and verifying (MRV) carbon sequestration in seagrass meadows. This project implements on-chain carbon credits with disturbance-based clawback mechanisms to ensure the integrity of blue carbon markets.

## Problem Statement

Seagrass meadows are among the most efficient carbon sinks on Earth, sequestering carbon up to 40 times faster than terrestrial forests. However, they face threats from anchor scarring, dredging, pollution, and eutrophication. Traditional carbon credit systems lack real-time monitoring and enforcement mechanisms, leading to over-crediting and reduced environmental impact.

## Solution

This system provides:

- **Transparent Registry**: On-chain registration of seagrass plot polygons with species composition, density metrics, and historical coverage data
- **Verifiable MRV**: Automated credit issuance based on biomass and soil carbon models validated by satellite imagery and field survey oracles
- **Integrity Enforcement**: Automatic credit slashing upon detection of disturbance events (anchor scarring, eutrophication, die-off)

## System Architecture

### Core Smart Contracts

#### 1. Seagrass Plot Registry (`seagrass-plot-registry.clar`)

Manages the registration and tracking of seagrass meadow plots:

- Register plot polygons with geographical coordinates
- Record species mix (e.g., Posidonia oceanica, Zostera marina)
- Track density measurements and historical coverage
- Verify ownership and management rights
- Update plot status and characteristics

#### 2. Blue Carbon MRV (`blue-carbon-mrv.clar`)

Handles carbon credit issuance through validated measurements:

- Process biomass and soil carbon calculations
- Integrate satellite imagery data from authorized oracles
- Validate field survey measurements
- Issue carbon credits based on verified sequestration
- Track credit lifecycle and provenance
- Maintain audit trails for compliance

#### 3. Disturbance Slashing (`disturbance-slashing.clar`)

Implements the clawback mechanism for environmental integrity:

- Monitor for verified disturbance events
- Process anchor scarring reports
- Detect eutrophication indicators
- Calculate proportional credit slashing
- Execute automatic credit reversals
- Maintain disturbance event history

## Key Features

### Transparency
All plot registrations, measurements, and credit issuances are recorded on-chain, providing complete transparency for stakeholders.

### Accountability
The disturbance-based slashing mechanism ensures that credit holders maintain the ecological integrity of protected seagrass meadows.

### Scalability
Modular contract design allows for easy integration with additional monitoring systems and expansion to new geographical regions.

### Interoperability
Credits are implemented as fungible tokens that can integrate with carbon markets and trading platforms.

## Use Cases

1. **Conservation Organizations**: Register and monitor protected seagrass areas while generating revenue through carbon credits
2. **Coastal Communities**: Participate in blue carbon markets by protecting local seagrass meadows
3. **Corporate Offsetters**: Purchase verified, high-integrity seagrass carbon credits with real-time monitoring
4. **Research Institutions**: Access transparent data for blue carbon research and methodology improvement

## Technical Stack

- **Smart Contract Language**: Clarity
- **Blockchain**: Stacks
- **Development Framework**: Clarinet
- **Data Sources**: Satellite imagery oracles, field survey systems

## Getting Started

### Prerequisites

- Clarinet CLI installed
- Basic understanding of Clarity smart contracts
- Familiarity with carbon market concepts

### Installation

```bash
git clone <repository-url>
cd Seagrass-Carbon-Protection-Market
clarinet check
```

### Running Tests

```bash
clarinet test
```

## Contract Interactions

### Registering a Plot

Register a new seagrass plot with species and density information through the `seagrass-plot-registry` contract.

### Issuing Credits

Submit verified measurements to the `blue-carbon-mrv` contract to receive carbon credits based on calculated sequestration.

### Monitoring Disturbances

Authorized oracles report disturbance events to the `disturbance-slashing` contract, which automatically processes credit reversals.

## Security Considerations

- Only authorized oracles can submit measurement and disturbance data
- Multi-signature requirements for critical registry updates
- Time-locked credit issuance to allow for verification periods
- Immutable audit trail for all transactions

## Future Enhancements

- Integration with additional blue carbon ecosystems (mangroves, salt marshes)
- Machine learning models for improved disturbance detection
- Cross-chain bridges for broader carbon market access
- Enhanced spatial analysis tools for plot management

## Contributing

Contributions are welcome! Please ensure all contracts pass `clarinet check` before submitting pull requests.

## License

MIT License

## Contact

For questions and collaboration inquiries, please open an issue in this repository.

---

**Note**: This system is designed for seagrass meadow protection and should be used in conjunction with proper ecological management practices and local regulatory compliance.
