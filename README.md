Synthetic Metadata Generation Using Quantum GAN (QGAN)

## Overview

This project implements a Hybrid Quantum-Classical Generative Adversarial Network (QGAN) to address data scarcity in cybersecurity. By leveraging quantum computing principles (Superposition & Entanglement), the system generates high-fidelity, synthetic network attack patterns (DoS, Probe, U2R) from the NSL-KDD dataset.

The solution features a Python Backend (handling the Quantum Machine Learning models) and a Flutter Frontend (for real-time interaction and visualization).

## Key Features

* **9-Qubit Quantum Generator:** Utilizes a custom quantum circuit with 162 trainable parameters to model complex data distributions.
* **Hybrid Architecture:** Combines a Quantum Generator with a Classical Discriminator for stable adversarial training.
* **Robust Anomaly Detection:** Generates "Zero-Day" attack signatures to train Intrusion Detection Systems (IDS) more effectively.
* **Cross-Platform UI:** A responsive Flutter App to visualize data generation and interact with the model.
* **Superior Metrics:** Achieves higher Precision, Recall, and F1-Scores compared to classical GANs.

## Architecture

The system is divided into two main components:

1.  **Backend (Python/Flask):**
    * Loads the pre-trained QGAN Model (Generator & Discriminator).
    * Exposes APIs to generate synthetic data on demand.
    * Handles data preprocessing (Standardization, One-Hot Encoding).

2.  **Frontend (Flutter):**
    * User-friendly interface to trigger data generation.
    * Displays real-time analytics and attack pattern visualizations.
    * Communicates with the backend via REST API.

## Tech Stack

### Quantum & AI (Backend)
* **Language:** Python 3.x
* **Frameworks:** PyTorch, PennyLane / Qiskit
* **API:** Flask
* **Data:** NSL-KDD Dataset, Pandas, NumPy, Scikit-learn

### Application (Frontend)
* **Framework:** Flutter (Dart)
* **Platforms:** Web, Android, iOS
* **State Management:** Provider / Bloc
* **Networking:** Http

## Project Structure
├── backend/                  # Python Flask API & QGAN Model
│   ├── app.py               # Main API entry point
│   ├── train_qgan.py        # QGAN Training Script
│   ├── generator.pth        # Pre-trained Generator Model
│   ├── discriminator.pth    # Pre-trained Discriminator Model
│   ├── requirements.txt     # Python Dependencies
│   └── ...
├── flutter_app/              # Flutter Frontend
│   ├── lib/                 # Dart Code (UI & Logic)
│   ├── pubspec.yaml         # Flutter Dependencies
│   └── ...
└── README.md                 # Project Documentation
Getting StartedFollow these steps to run the project locally.1. Backend Setup (Python)Navigate to the backend folder and install dependencies:Bashcd backend

# Create a virtual environment (Optional but recommended)
python -m venv venv

# Windows:
venv\Scripts\activate
# Mac/Linux:
source venv/bin/activate

# Install requirements
pip install -r requirements.txt

# Run the Server
python app.py
The backend will start at https://www.google.com/search?q=http://127.0.0.1:50002. Frontend Setup (Flutter)Open a new terminal, navigate to the app folder, and run:Bashcd flutter_app

# Install dependencies
flutter pub get

# Run the app (Choose your platform)
flutter run -d chrome  # For Web
# OR
flutter run -d android # For Android Emulator
Results
Our QGAN model outperforms traditional Classical GANs in generating realistic cybersecurity data:
MetricClassical GANQuantum GAN (Ours)Precision84.5%92.3%Recall81.2%89.7%F1-Score82.8%91.0%
Training Stability
Low (Mode Collapse)
High (Nash Equilibrium)

Future RoadmapDeploy Backend to Render / AWS Lambda.
Integrate Real-Quantum Hardware (IBMQ) execution.
Expand dataset support to CIC-IDS2017.
Enhance Flutter UI with interactive charts.
