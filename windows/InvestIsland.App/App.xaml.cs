using System.Threading;
using System.Windows;
using InvestIsland.App.State;
using InvestIsland.App.Views;

namespace InvestIsland.App;

public partial class App : Application
{
    private Mutex? _singleInstanceMutex;
    private AppState? _appState;
    private TaskbarIslandWindow? _islandWindow;
    private TrayIconController? _trayController;
    private ManagementWindow? _managementWindow;
    private SetupWizardWindow? _wizardWindow;

    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);

        _singleInstanceMutex = new Mutex(true, "InvestIsland_Windows_SingleInstance_Mutex", out bool createdNew);
        if (!createdNew)
        {
            Shutdown();
            return;
        }

        _appState = new AppState();
        _islandWindow = new TaskbarIslandWindow(_appState);
        _trayController = new TrayIconController(_appState);

        _appState.OpenManagementRequested += tab => Dispatcher.Invoke(() => ShowManagement(tab));
        _appState.OpenOnboardingRequested += () => Dispatcher.Invoke(ShowOnboarding);

        if (_appState.Settings.IsIslandVisible)
            _islandWindow.Show();

        if (!_appState.Settings.HasCompletedOnboarding)
            ShowOnboarding();
    }

    private void ShowOnboarding()
    {
        if (_appState is null) return;
        if (_wizardWindow is not null && _wizardWindow.IsLoaded)
        {
            _wizardWindow.Activate();
            return;
        }
        _wizardWindow = new SetupWizardWindow(_appState);
        _wizardWindow.Closed += (_, _) => _wizardWindow = null;
        _wizardWindow.Show();
        _wizardWindow.Activate();
    }

    private void ShowManagement(int tabIndex)
    {
        if (_appState is null) return;
        if (_managementWindow is not null && _managementWindow.IsLoaded)
        {
            _managementWindow.SelectTab(tabIndex);
            _managementWindow.Activate();
            return;
        }
        _managementWindow = new ManagementWindow(_appState, tabIndex);
        _managementWindow.Closed += (_, _) => _managementWindow = null;
        _managementWindow.Show();
        _managementWindow.Activate();
    }

    protected override void OnExit(ExitEventArgs e)
    {
        _trayController?.Dispose();
        _singleInstanceMutex?.ReleaseMutex();
        _singleInstanceMutex?.Dispose();
        base.OnExit(e);
    }
}
