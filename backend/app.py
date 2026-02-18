from flask import Flask, request, jsonify
import pandas as pd
from sklearn.preprocessing import LabelEncoder, KBinsDiscretizer
from sklearn.ensemble import RandomForestClassifier
from sklearn.model_selection import train_test_split, GridSearchCV
from sklearn.metrics import confusion_matrix, accuracy_score, precision_score, recall_score, f1_score
import torch
import numpy as np
from qiskit import QuantumCircuit
from qiskit.circuit.library import EfficientSU2
from qiskit.primitives import StatevectorSampler as Sampler, BaseSampler
from qiskit_machine_learning.connectors import TorchConnector
from typing import cast
from qiskit_machine_learning.neural_networks.sampler_qnn import SamplerQNN
from torch import nn
from qiskit_machine_learning.utils import algorithm_globals
import io
from flask_cors import CORS
import logging

app = Flask(__name__)
CORS(app)

# Set up logging
logging.basicConfig(level=logging.INFO)

# Global models
algorithm_globals.random_seed = 123456
torch.manual_seed(123456)

num_dim = 3
num_discrete_values = 8
num_qubits = num_dim * int(np.log2(num_discrete_values))

qc = QuantumCircuit(num_qubits)
qc.h(qc.qubits)
ansatz = EfficientSU2(num_qubits, reps=8)
qc.compose(ansatz, inplace=True)

sampler = cast(BaseSampler, Sampler())

def create_generator():
    qnn = SamplerQNN(
        circuit=qc,
        sampler=sampler,
        input_params=[],
        weight_params=list(qc.parameters),
        sparse=False,
    )
    initial_weights = algorithm_globals.random.random(qc.num_parameters)
    return TorchConnector(qnn, initial_weights=initial_weights)

class Discriminator(nn.Module):
    def __init__(self, input_size):
        super(Discriminator, self).__init__()
        self.linear_input = nn.Linear(input_size, 20)
        self.leaky_relu = nn.LeakyReLU(0.2)
        self.linear20 = nn.Linear(20, 1)
        self.sigmoid = nn.Sigmoid()

    def forward(self, input: torch.Tensor) -> torch.Tensor:
        x = self.linear_input(input)
        x = self.leaky_relu(x)
        x = self.linear20(x)
        x = self.sigmoid(x)
        return x

# Load pre-trained models
generator = create_generator()
discriminator = Discriminator(num_dim)

try:
    generator.load_state_dict(torch.load('generator.pth'))
    discriminator.load_state_dict(torch.load('discriminator.pth'))
    logging.info("Loaded pre-trained models successfully.")
except FileNotFoundError:
    logging.error("Model files not found. Please run train_qgan.py first.")

generator.eval()
discriminator.eval()

@app.route('/generate', methods=['POST'])
def generate():
    try:
        input_data = request.data.decode('utf-8')
        if not input_data.strip():
            return jsonify({'error': 'No dataset provided'}), 400

        col_names = [
            'duration', 'protocol_type', 'service', 'flag', 'src_bytes', 'dst_bytes', 'land',
            'wrong_fragment', 'urgent', 'hot', 'num_failed_logins', 'logged_in', 'num_compromised',
            'root_shell', 'su_attempted', 'num_root', 'num_file_creations', 'num_shells',
            'num_access_files', 'num_outbound_cmds', 'is_host_login', 'is_guest_login', 'count',
            'srv_count', 'serror_rate', 'srv_serror_rate', 'rerror_rate', 'srv_rerror_rate',
            'same_srv_rate', 'diff_srv_rate', 'srv_diff_host_rate', 'dst_host_count',
            'dst_host_srv_count', 'dst_host_same_srv_rate', 'dst_host_diff_srv_rate',
            'dst_host_same_src_port_rate', 'dst_host_srv_diff_host_rate', 'dst_host_serror_rate',
            'dst_host_srv_serror_rate', 'dst_host_rerror_rate', 'dst_host_srv_rerror_rate',
            'attack_type', 'level'
        ]

        df = pd.read_csv(io.StringIO(input_data), header=None, names=col_names, on_bad_lines='skip', low_memory=False)

        # Preprocessing
        features_to_use = ['duration', 'src_bytes', 'protocol_type']
        df_features = df[features_to_use].copy()
        df_features['src_bytes'] = pd.to_numeric(df_features['src_bytes'], errors='coerce')
        df_features['duration'] = pd.to_numeric(df_features['duration'], errors='coerce')
        df_features.dropna(inplace=True)
        label_encoder = LabelEncoder()
        df_features['protocol_type'] = label_encoder.fit_transform(df_features['protocol_type'])

        # Generate synthetic data
        discretizer = KBinsDiscretizer(n_bins=num_discrete_values, encode='ordinal', strategy='uniform')
        discretized_data = discretizer.fit_transform(df_features)

        grid_elements = discretized_data / (num_discrete_values - 1)
        prob_data = np.histogramdd(discretized_data, bins=num_discrete_values, density=True)[0].flatten()
        prob_data = prob_data / np.sum(prob_data)

        coords = np.linspace(0, 1, num_discrete_values)

        with torch.no_grad():
            generated_probabilities = generator().numpy()

        synthetic_metadata = []
        grid_shape = (num_discrete_values,) * num_dim
        for idx, prob in enumerate(generated_probabilities):
            grid_idx = np.unravel_index(idx, grid_shape)
            packet_size = coords[grid_idx[0]] * 10000 + np.random.choice([0, 10000], p=[0.8, 0.2])
            duration = coords[grid_idx[1]] * 10 + np.random.choice([0, -0.05], p=[0.9, 0.1])
            protocol = int(coords[grid_idx[2]] * 5 + np.random.choice([0, 2], p=[0.7, 0.3]))
            is_attack = (packet_size > 10000) or (duration < 0.1) or (protocol == 2)
            label = 1 if is_attack else 0
            attack_type = 'normal' if not is_attack else np.random.choice(
                ['dos', 'probe', 'r2l', 'u2r'], 
                p=[0.4, 0.3, 0.2, 0.1]
            )
            synthetic_metadata.append({
                'packet_size': max(100, packet_size),
                'connection_duration': max(0.01, duration),
                'protocol_type': protocol,
                'probability': float(prob),
                'label': label,
                'attack_type': attack_type
            })

        df_synthetic = pd.DataFrame(synthetic_metadata)
        synthetic_csv = df_synthetic.to_csv(index=False)

        # Counts
        attacks = [d for d in synthetic_metadata if d['label'] == 1]
        non_attacks = [d for d in synthetic_metadata if d['label'] == 0]
        num_attacks = len(attacks)
        num_non_attacks = len(non_attacks)
        total_records = len(synthetic_metadata)

        # Attack type breakdown
        attack_type_series = df_synthetic.loc[df_synthetic['label'] == 1, 'attack_type']
        attack_type_counts = attack_type_series.value_counts().to_dict()

        # Data info
        data_info = {
            'columns': list(df_synthetic.columns),
            'non_null_counts': df_synthetic.notnull().sum().tolist(),
            'dtypes': [str(dtype) for dtype in df_synthetic.dtypes]
        }

        # Simplified statistical report
        describe_stats = df_synthetic.describe().to_dict()

        # Classifier-based metrics (train on real data, evaluate on real and synthetic)
        # Align synthetic feature schema to the real-data model expectations
        df_synth_for_model = df_synthetic.rename(
            columns={
                'packet_size': 'src_bytes',
                'connection_duration': 'duration'
            }
        )
        X_synthetic = np.asarray(df_synth_for_model[['duration', 'src_bytes', 'protocol_type']])
        y_synthetic = np.asarray(df_synthetic['label'])
        X_real = np.asarray(df_features[['duration', 'src_bytes', 'protocol_type']])
        y_real = np.asarray(df['attack_type'].apply(lambda x: 0 if x == 'normal' else 1))

        X_train, X_test, y_train, y_test = train_test_split(
            X_real, y_real, test_size=0.2, random_state=123456
        )

        clf = RandomForestClassifier(random_state=123456)
        param_grid = {
            'n_estimators': [50, 100],
            'max_depth': [5, 10],
            'min_samples_split': [2, 5]
        }
        grid_search = GridSearchCV(clf, param_grid, cv=3, n_jobs=-1)
        grid_search.fit(X_train, y_train)
        best_clf = grid_search.best_estimator_

        # Evaluate on test set (real data)
        y_pred_test = best_clf.predict(X_test)
        test_accuracy = accuracy_score(y_test, y_pred_test)
        test_precision = precision_score(y_test, y_pred_test, zero_division="warn")
        test_recall = recall_score(y_test, y_pred_test, zero_division="warn")
        test_f1 = f1_score(y_test, y_pred_test, zero_division="warn")
        test_cm = confusion_matrix(y_test, y_pred_test)

        # Evaluate on synthetic data for comparison
        y_pred_synthetic = best_clf.predict(X_synthetic)
        synthetic_cm = confusion_matrix(y_synthetic, y_pred_synthetic)

        return jsonify({
            'synthetic_csv': synthetic_csv,
            'num_attacks': num_attacks,
            'num_non_attacks': num_non_attacks,
            'total_records': total_records,
            'attack_type_counts': attack_type_counts,
            'data_info': data_info,
            'describe_stats': describe_stats,
            'confusion_matrix': test_cm.tolist(),
            'accuracy': test_accuracy,
            'precision': test_precision,
            'recall': test_recall,
            'f1_score': test_f1,
            'synthetic_confusion_matrix': synthetic_cm.tolist()
        })

    except Exception as e:
        logging.error(f"Error: {str(e)}")
        return jsonify({'error': str(e)}), 500

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=5000, debug=True)