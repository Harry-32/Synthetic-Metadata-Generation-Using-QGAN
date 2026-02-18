import pandas as pd
from sklearn.preprocessing import LabelEncoder, KBinsDiscretizer
import torch
import numpy as np
from qiskit import QuantumCircuit
from qiskit.circuit.library import EfficientSU2
from qiskit.primitives import StatevectorSampler as Sampler
from qiskit_machine_learning.connectors import TorchConnector
from qiskit_machine_learning.neural_networks import SamplerQNN
from torch import nn
from torch.optim import Adam
from scipy.stats import entropy
from qiskit_machine_learning.utils import algorithm_globals
import time
import os

# Set seeds for reproducibility
algorithm_globals.random_seed = 123456
torch.manual_seed(123456)

# Load your dataset (replace with your actual file path)
train_file_path = r'C:\Users\micha\QGAN_Implementation\flutter_application_1\backend\KDDTest+.txt'
col_names = ['duration', 'protocol_type', 'service', 'flag', 'src_bytes', 'dst_bytes',
            'land', 'wrong_fragment', 'urgent', 'hot', 'num_failed_logins',
            'logged_in', 'num_compromised', 'root_shell', 'su_attempted',
            'num_root', 'num_file_creations', 'num_shells', 'num_access_files',
            'num_outbound_cmds', 'is_host_login', 'is_guest_login', 'count',
            'srv_count', 'serror_rate', 'srv_serror_rate', 'rerror_rate',
            'srv_rerror_rate', 'same_srv_rate', 'diff_srv_rate',
            'srv_diff_host_rate', 'dst_host_count', 'dst_host_srv_count',
            'dst_host_same_srv_rate', 'dst_host_diff_srv_rate',
            'dst_host_same_src_port_rate', 'dst_host_srv_diff_host_rate',
            'dst_host_serror_rate', 'dst_host_srv_serror_rate',
            'dst_host_rerror_rate', 'dst_host_srv_rerror_rate', 'attack_type', 'level']

df = pd.read_csv(train_file_path, header=None, names=col_names, on_bad_lines='skip', low_memory=False)

# Preprocessing (same as your code)
features_to_use = ['duration', 'src_bytes', 'protocol_type']
df_features = df[features_to_use].copy()

        # Convert to numeric
df_features['src_bytes'] = pd.to_numeric(df_features['src_bytes'], errors='coerce')
df_features['duration'] = pd.to_numeric(df_features['duration'], errors='coerce')
df_features.dropna(inplace=True)

        # Label encode protocol_type
label_encoder = LabelEncoder()
df_features['protocol_type'] = label_encoder.fit_transform(df_features['protocol_type'])

num_discrete_values = 8
discretizer = KBinsDiscretizer(n_bins=num_discrete_values, encode='ordinal', strategy='uniform')
discretized_data = discretizer.fit_transform(df_features)

num_dim = 3
num_qubits = num_dim * int(np.log2(num_discrete_values))

grid_elements = discretized_data / (num_discrete_values - 1)
prob_data = np.histogramdd(discretized_data, bins=num_discrete_values, density=True)[0].flatten()
prob_data = prob_data / np.sum(prob_data)
coords = np.linspace(0, 1, num_discrete_values)

        # Quantum circuit
algorithm_globals.random_seed = 123456
torch.manual_seed(123456)

qc = QuantumCircuit(num_qubits)
qc.h(qc.qubits)
ansatz = EfficientSU2(num_qubits, reps=8)
qc.compose(ansatz, inplace=True)

sampler = Sampler()

def create_generator():
    qnn = SamplerQNN(
        circuit=qc,
        sampler=sampler,
        input_params=[],
        weight_params=qc.parameters,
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

generator = create_generator()
discriminator = Discriminator(num_dim)

def adversarial_loss(input, target, w):
    bce_loss = target * torch.log(input + 1e-10) + (1 - target) * torch.log(1 - input + 1e-10)
    weighted_loss = w * bce_loss
    return -torch.sum(weighted_loss)

lr = 0.01
b1 = 0.7
b2 = 0.999
generator_optimizer = Adam(generator.parameters(), lr=lr, betas=(b1, b2), weight_decay=0.005)
discriminator_optimizer = Adam(discriminator.parameters(), lr=lr, betas=(b1, b2), weight_decay=0.005)

n_epochs = 50
num_qnn_outputs = num_discrete_values**num_dim
generator_loss_values = []
discriminator_loss_values = []
entropy_values = []
batch_size = 500

start = time.time()
for epoch in range(n_epochs):
    valid = torch.ones(batch_size, 1, dtype=torch.float)
    fake = torch.zeros(batch_size, 1, dtype=torch.float)
    for i in range(0, len(prob_data), batch_size):
        batch_data = prob_data[i:i+batch_size]
        batch_samples = grid_elements[i:i+batch_size]
        if len(batch_data) < batch_size:
            continue
        real_dist = torch.tensor(batch_data, dtype=torch.float).reshape(-1, 1)
        samples = torch.tensor(batch_samples, dtype=torch.float)
        disc_value = discriminator(samples)
        gen_dist = generator(torch.tensor([])).reshape(-1, 1)[:batch_size]
        gen_dist = gen_dist * 1.2 + torch.tensor(np.random.normal(0, 0.1, gen_dist.shape), dtype=torch.float)
        generator_optimizer.zero_grad()
        generator_loss = adversarial_loss(disc_value, valid, gen_dist)
        generator_loss_values.append(generator_loss.detach().item())
        generator_loss.backward(retain_graph=True)
        generator_optimizer.step()
        discriminator_optimizer.zero_grad()
        real_loss = adversarial_loss(disc_value, valid, real_dist)
        fake_loss = adversarial_loss(disc_value, fake, gen_dist.detach())
        discriminator_loss = (real_loss + fake_loss) / 2
        discriminator_loss_values.append(discriminator_loss.detach().item())
        discriminator_loss.backward()
        discriminator_optimizer.step()
        entropy_value = entropy(gen_dist.detach().squeeze().numpy(), batch_data)
        entropy_values.append(entropy_value)

elapsed = time.time() - start
print(f"Fit in {elapsed:0.2f} sec")

# Save models
torch.save(generator.state_dict(), 'generator.pth')
torch.save(discriminator.state_dict(), 'discriminator.pth')
print("Models saved as generator.pth and discriminator.pth")