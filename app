plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
    id("org.jetbrains.kotlin.plugin.serialization")
}

android {
    namespace = "br.com.exemplo.controlefinanceiro"
    compileSdk = 36

    defaultConfig {
        applicationId = "br.com.exemplo.controlefinanceiro"
        minSdk = 23
        targetSdk = 36
        versionCode = 1
        versionName = "1.0"
    }

    buildFeatures { compose = true }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
}

dependencies {
    val composeBom = platform("androidx.compose:compose-bom:2025.12.00")
    implementation(composeBom)
    androidTestImplementation(composeBom)

    implementation("androidx.core:core-ktx:1.17.0")
    implementation("androidx.activity:activity-compose:1.12.2")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.10.0")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.10.0")
    implementation("androidx.lifecycle:lifecycle-viewmodel-ktx:2.10.0")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.ui:ui-tooling-preview")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")

    implementation("androidx.navigation3:navigation3-runtime:1.2.2")
    implementation("androidx.navigation3:navigation3-ui:1.2.2")
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.9.0")

    debugImplementation("androidx.compose.ui:ui-tooling")
}

<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <application
        android:allowBackup="false"
        android:label="Meu Controle Financeiro"
        android:theme="@style/Theme.ControleFinanceiro"
        android:supportsRtl="true">
        <activity
            android:name=".MainActivity"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
    </application>
</manifest>

<resources>
    <string name="app_name">Meu Controle Financeiro</string>
</resources>

<resources>
    <style name="Theme.ControleFinanceiro" parent="android:style/Theme.Material.Light.NoActionBar">
        <item name="android:fontFamily">sans</item>
        <item name="android:statusBarColor">#101827</item>
        <item name="android:navigationBarColor">#101827</item>
        <item name="android:windowLightStatusBar">false</item>
        <item name="android:windowActionModeOverlay">true</item>
    </style>
</resources>

package br.com.exemplo.controlefinanceiro

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import br.com.exemplo.controlefinanceiro.data.FinanceRepository
import br.com.exemplo.controlefinanceiro.data.FinanceTransaction
import br.com.exemplo.controlefinanceiro.data.TransactionType
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

 data class FinanceUiState(
    val transactions: List<FinanceTransaction> = emptyList(),
    val isLoading: Boolean = false,
    val isSaving: Boolean = false,
    val error: String? = null,
    val message: String? = null
) {
    val income: Double get() = transactions.filter { it.type == TransactionType.INCOME }.sumOf { it.amount }
    val expenses: Double get() = transactions.filter { it.type == TransactionType.EXPENSE }.sumOf { it.amount }
    val balance: Double get() = income - expenses
}

class FinanceViewModel : ViewModel() {
    private val repository = FinanceRepository()
    private val _uiState = MutableStateFlow(FinanceUiState(isLoading = true))
    val uiState: StateFlow<FinanceUiState> = _uiState.asStateFlow()
    private var nextId = 100L

    init { refresh() }

    fun refresh() {
        viewModelScope.launch {
            _uiState.value = _uiState.value.copy(isLoading = true, error = null, message = null)
            runCatching { repository.getTransactions() }
                .onSuccess { _uiState.value = _uiState.value.copy(transactions = it, isLoading = false) }
                .onFailure { _uiState.value = _uiState.value.copy(isLoading = false, error = "Não foi possível carregar os lançamentos.") }
        }
    }

    fun addTransaction(title: String, amountText: String, type: TransactionType, category: String, note: String) {
        val amount = amountText.replace(',', '.').toDoubleOrNull()
        if (title.isBlank()) {
            _uiState.value = _uiState.value.copy(error = "Informe uma descrição.", message = null)
            return
        }
        if (amount == null || amount <= 0.0) {
            _uiState.value = _uiState.value.copy(error = "Informe um valor maior que zero.", message = null)
            return
        }
        viewModelScope.launch {
            _uiState.value = _uiState.value.copy(isSaving = true, error = null, message = null)
            val item = FinanceTransaction(
                id = nextId++, title = title.trim(), amount = amount, type = type,
                category = category.trim().ifBlank { null }, note = note.trim().ifBlank { null }
            )
            runCatching { repository.addTransaction(item); repository.getTransactions() }
                .onSuccess { _uiState.value = _uiState.value.copy(transactions = it, isSaving = false, message = "Lançamento salvo com sucesso." ) }
                .onFailure { _uiState.value = _uiState.value.copy(isSaving = false, error = "Erro ao salvar. Tente novamente.") }
        }
    }

    fun clearFeedback() { _uiState.value = _uiState.value.copy(error = null, message = null) }
}

package br.com.exemplo.controlefinanceiro.screens

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.ListAlt
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import br.com.exemplo.controlefinanceiro.FinanceUiState
import br.com.exemplo.controlefinanceiro.data.FinanceTransaction
import br.com.exemplo.controlefinanceiro.data.TransactionType

@Composable
fun DashboardScreen(
    state: FinanceUiState,
    onTransactions: () -> Unit,
    onAdd: () -> Unit,
    onRefresh: () -> Unit,
    onClearFeedback: () -> Unit
) {
    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(20.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        item {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween, modifier = Modifier.fillMaxWidth()) {
                Column(Modifier.weight(1f)) {
                    Text("Olá!", style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.primary)
                    Text("Meu financeiro", style = MaterialTheme.typography.headlineMedium)
                    Text("Resumo das suas movimentações", style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurface.copy(alpha = .65f))
                }
                FloatingActionButton(onClick = onAdd) { Icon(Icons.Default.Add, contentDescription = "Adicionar lançamento") }
            }
        }
        item { FeedbackMessage(state.error, state.message) }
        item {
            Card(colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant), modifier = Modifier.fillMaxWidth()) {
                Column(Modifier.padding(20.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("Saldo atual", color = MaterialTheme.colorScheme.onSurface.copy(alpha = .7f))
                    Text(money(state.balance), style = MaterialTheme.typography.headlineLarge, color = MaterialTheme.colorScheme.primary)
                    Spacer(Modifier.height(6.dp))
                    LabelValue("Receitas", money(state.income), MaterialTheme.colorScheme.primary)
                    LabelValue("Despesas", money(state.expenses), MaterialTheme.colorScheme.error)
                }
            }
        }
        item {
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                Button(onClick = onTransactions, modifier = Modifier.weight(1f)) { Icon(Icons.Default.ListAlt, contentDescription = null); Text(" Ver lançamentos") }
                OutlinedButton(onClick = onRefresh) { Text("Atualizar") }
            }
        }
        item { Text("Últimas movimentações", style = MaterialTheme.typography.titleLarge) }
        if (state.isLoading) {
            item { Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) { CircularProgressIndicator() } }
        } else if (state.transactions.isEmpty()) {
            item { Text("Nenhum lançamento ainda. Toque no botão + para começar.", color = MaterialTheme.colorScheme.onSurface.copy(alpha = .7f)) }
        } else {
            items(state.transactions.take(4), key = { it.id }) { item -> TransactionRow(item) }
        }
    }
}

@Composable
fun TransactionRow(item: FinanceTransaction) {
    Card(modifier = Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface)) {
        Row(Modifier.fillMaxWidth().padding(16.dp), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text(item.title, style = MaterialTheme.typography.titleMedium)
                Text(item.category ?: "Sem categoria", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurface.copy(alpha = .65f))
            }
            Text(
                (if (item.type == TransactionType.INCOME) "+ " else "− ") + money(item.amount),
                color = if (item.type == TransactionType.INCOME) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.error,
                style = MaterialTheme.typography.titleMedium
            )
        }
    }
}

package br.com.exemplo.controlefinanceiro.screens

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import br.com.exemplo.controlefinanceiro.FinanceUiState
import br.com.exemplo.controlefinanceiro.data.TransactionType

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AddTransactionScreen(
    state: FinanceUiState,
    onBack: () -> Unit,
    onSave: (String, String, TransactionType, String, String) -> Unit,
    onSaved: () -> Unit,
    onClearFeedback: () -> Unit
) {
    var title by remember { mutableStateOf("") }
    var amount by remember { mutableStateOf("") }
    var category by remember { mutableStateOf("") }
    var note by remember { mutableStateOf("") }
    var type by remember { mutableStateOf(TransactionType.EXPENSE) }

    LaunchedEffect(state.message) {
        if (state.message != null && !state.isSaving) onSaved()
    }

    Column(
        modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Voltar") }
            ScreenTitle("Novo lançamento", "Informe os dados da movimentação")
        }
        FeedbackMessage(state.error, state.message)
        Text("Tipo de lançamento", style = MaterialTheme.typography.titleMedium)
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            FilterChip(selected = type == TransactionType.EXPENSE, onClick = { type = TransactionType.EXPENSE }, label = { Text("Despesa") })
            FilterChip(selected = type == TransactionType.INCOME, onClick = { type = TransactionType.INCOME }, label = { Text("Receita") })
        }
        OutlinedTextField(value = title, onValueChange = { title = it }, label = { Text("Descrição *") }, modifier = Modifier.fillMaxWidth(), singleLine = true)
        OutlinedTextField(value = amount, onValueChange = { amount = it.filter { c -> c.isDigit() || c == ',' || c == '.' } }, label = { Text("Valor (R$) *") }, modifier = Modifier.fillMaxWidth(), singleLine = true)
        OutlinedTextField(value = category, onValueChange = { category = it }, label = { Text("Categoria (opcional)") }, modifier = Modifier.fillMaxWidth(), singleLine = true)
        OutlinedTextField(value = note, onValueChange = { note = it }, label = { Text("Observação (opcional)") }, modifier = Modifier.fillMaxWidth(), minLines = 3)
        Spacer(Modifier.height(4.dp))
        Button(
            onClick = { onClearFeedback(); onSave(title, amount, type, category, note) },
            enabled = !state.isSaving,
            modifier = Modifier.fillMaxWidth()
        ) {
            if (state.isSaving) {
                CircularProgressIndicator(modifier = Modifier.height(18.dp), strokeWidth = 2.dp)
                Text(" Salvando...")
            } else Text("Salvar lançamento")
        }
        Text("* Campos obrigatórios", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurface.copy(alpha = .6f))
    }
}

package br.com.exemplo.controlefinanceiro.screens

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import java.text.NumberFormat
import java.util.Locale

fun money(value: Double): String = NumberFormat.getCurrencyInstance(Locale("pt", "BR")).format(value)

@Composable
fun ScreenTitle(title: String, subtitle: String? = null) {
    androidx.compose.foundation.layout.Column(modifier = Modifier.fillMaxWidth().padding(bottom = 18.dp)) {
        Text(title, style = MaterialTheme.typography.headlineMedium)
        if (subtitle != null) Text(subtitle, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurface.copy(alpha = .65f))
    }
}

@Composable
fun FeedbackMessage(error: String?, message: String?) {
    val text = error ?: message ?: return
    val color = if (error != null) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.primary
    Text(text, color = color, style = MaterialTheme.typography.bodyMedium, modifier = Modifier.fillMaxWidth().padding(vertical = 8.dp))
}

@Composable
fun LabelValue(label: String, value: String, valueColor: androidx.compose.ui.graphics.Color = MaterialTheme.colorScheme.onSurface) {
    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
        Text(label, color = MaterialTheme.colorScheme.onSurface.copy(alpha = .7f))
        Text(value, color = valueColor, style = MaterialTheme.typography.titleMedium)
    }
}

package br.com.exemplo.controlefinanceiro.screens

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Add
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import br.com.exemplo.controlefinanceiro.FinanceUiState

@Composable
fun TransactionsScreen(state: FinanceUiState, onBack: () -> Unit, onAdd: () -> Unit, onClearFeedback: () -> Unit) {
    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(20.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        item {
            Row(verticalAlignment = Alignment.CenterVertically) {
                IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Voltar") }
                androidx.compose.foundation.layout.Column(Modifier.weight(1f)) {
                    Text("Lançamentos", style = MaterialTheme.typography.headlineMedium)
                    Text("Receitas e despesas cadastradas", style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurface.copy(alpha = .65f))
                }
            }
        }
        item { FeedbackMessage(state.error, state.message) }
        if (state.isLoading) {
            item { Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) { CircularProgressIndicator() } }
        } else if (state.transactions.isEmpty()) {
            item { Text("Sua lista está vazia. Adicione seu primeiro lançamento.", color = MaterialTheme.colorScheme.onSurface.copy(alpha = .7f)) }
        } else {
            items(state.transactions, key = { it.id }) { TransactionRow(it) }
        }
        item {
            FloatingActionButton(onClick = onAdd, modifier = Modifier.padding(top = 8.dp)) {
                Icon(Icons.Default.Add, contentDescription = "Adicionar lançamento")
            }
        }
    }
}

package br.com.exemplo.controlefinanceiro

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.navigation3.runtime.NavKey
import androidx.navigation3.runtime.entryProvider
import androidx.navigation3.runtime.rememberNavBackStack
import androidx.navigation3.ui.NavDisplay
import br.com.exemplo.controlefinanceiro.navigation.AddTransactionRoute
import br.com.exemplo.controlefinanceiro.navigation.DashboardRoute
import br.com.exemplo.controlefinanceiro.navigation.TransactionsRoute
import br.com.exemplo.controlefinanceiro.screens.AddTransactionScreen
import br.com.exemplo.controlefinanceiro.screens.DashboardScreen
import br.com.exemplo.controlefinanceiro.screens.TransactionsScreen
import br.com.exemplo.controlefinanceiro.ui.FinanceTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            FinanceTheme {
                val financeViewModel: FinanceViewModel = viewModel()
                val state by financeViewModel.uiState.collectAsState()
                val backStack = rememberNavBackStack(DashboardRoute)
                val navigate: (NavKey) -> Unit = { key -> backStack.add(key) }
                Surface(modifier = androidx.compose.ui.Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
                    NavDisplay(
                        backStack = backStack,
                        onBack = { if (backStack.size > 1) backStack.removeLastOrNull() },
                        entryProvider = entryProvider {
                            entry<DashboardRoute> {
                                DashboardScreen(state, onTransactions = { navigate(TransactionsRoute) }, onAdd = { financeViewModel.clearFeedback(); navigate(AddTransactionRoute) }, onRefresh = financeViewModel::refresh, onClearFeedback = financeViewModel::clearFeedback)
                            }
                            entry<TransactionsRoute> {
                                TransactionsScreen(state, onBack = { if (backStack.size > 1) backStack.removeLastOrNull() }, onAdd = { financeViewModel.clearFeedback(); navigate(AddTransactionRoute) }, onClearFeedback = financeViewModel::clearFeedback)
                            }
                            entry<AddTransactionRoute> {
                                AddTransactionScreen(
                                    state = state,
                                    onBack = { if (backStack.size > 1) backStack.removeLastOrNull() },
                                    onSave = { title, amount, type, category, note -> financeViewModel.addTransaction(title, amount, type, category, note) },
                                    onSaved = { if (state.message != null && !state.isSaving) { financeViewModel.clearFeedback(); if (backStack.size > 1) backStack.removeLastOrNull() } },
                                    onClearFeedback = financeViewModel::clearFeedback
                                )
                            }
                        }
                    )
                }
            }
        }
    }
}

package br.com.exemplo.controlefinanceiro.navigation

import androidx.navigation3.runtime.NavKey
import kotlinx.serialization.Serializable

@Serializable data object DashboardRoute : NavKey
@Serializable data object TransactionsRoute : NavKey
@Serializable data object AddTransactionRoute : NavKey

package br.com.exemplo.controlefinanceiro.data

import kotlinx.serialization.Serializable

@Serializable
enum class TransactionType { INCOME, EXPENSE }

@Serializable
data class FinanceTransaction(
    val id: Long,
    val title: String,
    val amount: Double,
    val type: TransactionType,
    val category: String? = null,
    val note: String? = null,
    val day: Int? = null
)

package br.com.exemplo.controlefinanceiro.data

import kotlinx.coroutines.delay

/** Repositório demonstrativo: os dados ficam em memória e são reiniciados ao fechar o app. */
class FinanceRepository {
    private val transactions = mutableListOf(
        FinanceTransaction(1, "Salário", 3200.0, TransactionType.INCOME, "Trabalho", day = 5),
        FinanceTransaction(2, "Mercado", 245.80, TransactionType.EXPENSE, "Alimentação", day = 8),
        FinanceTransaction(3, "Internet", 99.90, TransactionType.EXPENSE, "Casa", day = 10),
        FinanceTransaction(4, "Freelance", 450.0, TransactionType.INCOME, "Extra", day = 12)
    )

    suspend fun getTransactions(): List<FinanceTransaction> {
        delay(450)
        return transactions.toList().sortedByDescending { it.id }
    }

    suspend fun addTransaction(item: FinanceTransaction) {
        delay(650)
        transactions.add(item)
    }
}

package br.com.exemplo.controlefinanceiro.ui

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

private val FinanceColors = darkColorScheme(
    primary = Color(0xFF65D6A6),
    onPrimary = Color(0xFF06291C),
    secondary = Color(0xFF8DB8FF),
    background = Color(0xFF0B1220),
    surface = Color(0xFF151F30),
    surfaceVariant = Color(0xFF202D40),
    onBackground = Color(0xFFF3F6FA),
    onSurface = Color(0xFFF3F6FA),
    error = Color(0xFFFF7B83)
)

@Composable
fun FinanceTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = FinanceColors, content = content)
}
