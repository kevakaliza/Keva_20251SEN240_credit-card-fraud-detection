# Business Process Explanation: Credit Card Fraud Detection

**Student:** Nyirishema Kaliza Keva  
**Student ID:** 20251SEN240  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Institution:** Adventist University of Central Africa (AUCA)

## 1. Introduction

The credit card fraud detection process is designed to identify suspicious transactions and help prevent financial losses. Since many card transactions take place every day, manually checking every transaction is difficult and time-consuming. This process uses a fraud detection system to examine transaction information and identify activities that may require further investigation.

## 2. Actors and Their Responsibilities

The process involves several actors:

- **Cardholder:** Provides card details and initiates a payment.
- **Merchant:** Receives the payment details and submits the payment request.
- **Payment Processor:** Processes and forwards the payment request.
- **Bank:** Checks account information and handles transaction authorization.
- **Fraud Detection System:** Receives transaction data, retrieves account history, calculates a risk score and evaluates transactions against fraud detection rules.
- **Fraud Analyst:** Reviews flagged transactions and determines whether they are genuinely fraudulent.

## 3. Description of the Business Process

The process begins when a cardholder provides their card details to make a payment. The payment request is processed and forwarded by the payment processor. The bank checks the account information and handles authorization.

The transaction information is then received by the Fraud Detection System for analysis. The system retrieves the account's transaction history and calculates an account risk score. It evaluates the transaction amount against the defined fraud detection rules.

A decision is made to determine whether the transaction meets the suspicious-activity rules. If it does not, the transaction is recorded as normal. If it meets the rules, the system creates a fraud flag and sends the case for review by a Fraud Analyst.

The analyst reviews the flagged transaction and decides whether it is actually fraudulent. If fraud is confirmed, the bank is notified. If the transaction is considered legitimate, the fraud flag is cleared.

## 4. Data and Information Flow

The process involves retrieving existing account and transaction information, recording normal transactions and creating fraud flag records for suspicious transactions. The retrieved account history and calculated risk score help the system make decisions. Information generated during the process can also support further investigation and record keeping.

## 5. Expected Outcome

The expected outcome is to identify potentially fraudulent transactions and allow them to be investigated. The process reduces the need for manual checking of every transaction and provides the bank with organized information for monitoring and decision-making. It also creates a foundation for implementing the fraud detection database using Oracle PL/SQL.
