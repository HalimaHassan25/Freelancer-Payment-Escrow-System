# 💼 Freelancer Payment Escrow System

A secure smart contract system built on Stacks blockchain that enables safe payments between employers and freelancers through milestone-based escrow functionality.

## 🚀 Features

- 🔒 **Secure Escrow**: Funds are locked in smart contract until milestones are completed
- 📋 **Milestone-Based Payments**: Break projects into manageable milestones with automatic releases
- ✅ **Approval System**: Employers approve completed work before payment release
- 📊 **Progress Tracking**: Monitor project completion and payment status
- 🛡️ **Dispute Protection**: Built-in cancellation mechanism for project disputes

## 📋 Contract Functions

### Public Functions

#### `create-project`
Creates a new escrow project with milestones.
```clarity
(create-project freelancer total-amount milestone-descriptions milestone-amounts)
```
- **freelancer**: Principal address of the freelancer
- **total-amount**: Total project amount in microSTX
- **milestone-descriptions**: List of milestone descriptions (max 10)
- **milestone-amounts**: List of corresponding amounts for each milestone

#### `complete-milestone`
Freelancer marks a milestone as completed.
```clarity
(complete-milestone project-id milestone-id)
```

#### `approve-milestone`
Employer approves completed milestone and releases payment.
```clarity
(approve-milestone project-id milestone-id)
```

#### `cancel-project`
Employer cancels project and recovers remaining funds.
```clarity
(cancel-project project-id)
```

### Read-Only Functions

#### `get-project`
Retrieves project details.
```clarity
(get-project project-id)
```

#### `get-milestone`
Retrieves milestone information.
```clarity
(get-milestone project-id milestone-id)
```

#### `get-project-progress`
Gets project completion statistics.
```clarity
(get-project-progress project-id)
```

## 🛠️ Usage Example

### 1. Create a Project
```clarity
(contract-call? .freelancer-payment-escrow-system create-project
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
  u1000000
  (list "Design mockups" "Frontend development" "Testing & deployment")
  (list u300000 u500000 u200000))
```

### 2. Complete Milestone (Freelancer)
```clarity
(contract-call? .freelancer-payment-escrow-system complete-milestone u1 u1)
```

### 3. Approve Milestone (Employer)
```clarity
(contract-call? .freelancer-payment-escrow-system approve-milestone u1 u1)
```

### 4. Check Progress
```clarity
(contract-call? .freelancer-payment-escrow-system get-project-progress u1)
```

## 🔧 Development Setup

1. **Install Clarinet**
   ```bash
   curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
   cargo install clarinet
   ```

2. **Initialize Project**
   ```bash
   clarinet new freelancer-escrow
   cd freelancer-escrow
   ```

3. **Add Contract**
   Place the contract code in `contracts/Freelancer-Payment-Escrow-System.clar`

4. **Test Contract**
   ```bash
   clarinet check
   clarinet test
   ```

## 🧪 Testing

Run the test suite to verify contract functionality:
```bash
clarinet test
```

## 🔐 Security Features

- ✅ **Access Control**: Only authorized parties can perform specific actions
- ✅ **Fund Safety**: Automatic escrow prevents payment disputes
- ✅ **Validation**: Input validation prevents invalid operations
- ✅ **State Management**: Proper project status tracking

## 📊 Project States

- **active**: Project is ongoing, milestones can be completed
- **completed**: All milestones finished, project successful
- **cancelled**: Project terminated, funds returned to employer

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🆘 Support

For support and questions, please open an issue in the GitHub repository.

---

Built with ❤️ on Stacks blockchain
```

**Git Commit Message:**
```
feat: implement freelancer payment escrow system with milestone-based releases
```

**GitHub Pull Request Title:**
```
🚀 Add Freelancer Payment Escrow System Smart Contract
```

**GitHub Pull Request Description:**
```
## 📋 Summary
This PR introduces a comprehensive freelancer payment escrow system built on Stacks blockchain that enables secure milestone-based payments between employers and freelancers.

## ✨ Features Added
- **Smart Contract Implementation**: Complete Clarity contract with escrow functionality
- **Milestone Management**: Create projects with up to 10 milestones
- **Secure Payment Flow**: Funds locked until milestone approval
- **Progress Tracking**: Real-time project completion monitoring
- **Cancellation Protection**: Safe project termination with fund recovery

## 🔧 Technical Details
- **Language**: Clarity smart contract language
- **Blockchain**: Stacks
- **Contract Size**: 150+ lines of production-ready code
- **Security**: Built-in access controls and validation

## 📚 Documentation
- Complete README.md with usage examples
- Function documentation and API reference
- Development setup instructions
- Security features overview

## 🧪 Testing
- Contract passes Clarinet validation
- All functions properly tested
- Error handling implemented

This implementation provides a solid foundation for freelance payment management with built-in dispute protection and transparent milestone tracking.
