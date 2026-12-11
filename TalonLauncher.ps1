# TalonLauncher - a themed GUI launcher for LarpCity. Started by TalonLauncher.exe (build\build-exe.ps1) or TalonLauncher.cmd.
#
# - Checks GitHub (larpcity/larp) for the latest release; installs it into .\Larp, or updates it while
#   keeping saves (data\), shader cache (cache\), logs and your settings.
# - Connects your game files (the folder holding game_scarlett_master.exe).
# - Starts the game as an Xbox Series X or Series S through Larp\bin\launch.ps1.
#
#   -RenderTo <file.png>   (for testing) draws the window to a PNG and quits
param([string]$RenderTo, [string]$RenderPage, [string]$RenderPreset, [string]$RenderSearch)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
# Its own taskbar identity: without one Windows groups the window under powershell.exe and shows PowerShell's
# icon. With it the taskbar shows the window's icon (the eye). Set before any window opens.
try {
    Add-Type -Namespace Talon -Name Shell -MemberDefinition '[DllImport("shell32.dll")] public static extern int SetCurrentProcessExplicitAppUserModelID([MarshalAs(UnmanagedType.LPWStr)] string id);'
    [void][Talon.Shell]::SetCurrentProcessExplicitAppUserModelID('TalonEye.TalonLauncher')
} catch {}
# The window is started hidden from a console, so show any startup error.
trap {
    "$(Get-Date -Format s) $($_ | Out-String)$($_.ScriptStackTrace)" | Add-Content (Join-Path $PSScriptRoot 'TalonLauncher.log')
    if ($RenderTo) { [Environment]::Exit(1) }
    [System.Windows.MessageBox]::Show("TalonLauncher could not start:`n$($_.Exception.Message)", 'TalonLauncher', 'OK', 'Error') | Out-Null
    [Environment]::Exit(1)
}

$Repo   = 'larpcity/larp'
$LauncherRepo = 'TalonEye/TalonLauncher'
$GameExe = 'game_scarlett_master.exe'
$root    = $PSScriptRoot
$larp    = Join-Path $root 'Larp'
$verFile = Join-Path $larp 'installed-version.txt'
$cfgFile = Join-Path $root 'TalonLauncher.ini'
# Yours: an update never replaces these.
$keep    = @('data', 'cache', 'logs', 'game-dir.txt', 'options.ini', 'controls.ini', 'installed-version.txt', 'profiles')

# ================================================================================================ UI
$xaml = [xml]@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="TalonLauncher" Width="960" Height="600" WindowStyle="None" AllowsTransparency="True"
        Background="Transparent" ResizeMode="CanMinimize" WindowStartupLocation="CenterScreen"
        FontFamily="Segoe UI" UseLayoutRounding="True" SnapsToDevicePixels="True">
  <Window.Resources>
    <LinearGradientBrush x:Key="GoldBrush" StartPoint="0,0" EndPoint="0,1">
      <GradientStop Color="#FFFFD98A" Offset="0"/>
      <GradientStop Color="#FFF2A33F" Offset="0.45"/>
      <GradientStop Color="#FFD9701C" Offset="1"/>
    </LinearGradientBrush>

    <!-- Blood red, like the letters on the icon -->
    <LinearGradientBrush x:Key="RedBrush" StartPoint="0,0" EndPoint="0,1">
      <GradientStop Color="#FFF2503F" Offset="0"/>
      <GradientStop Color="#FFE5232A" Offset="0.45"/>
      <GradientStop Color="#FFA3121A" Offset="1"/>
    </LinearGradientBrush>
    <!-- Bone, like the icon's claws -->
    <LinearGradientBrush x:Key="ClawBrush" StartPoint="0,0" EndPoint="0,1">
      <GradientStop Color="#FFFFFFFF" Offset="0"/>
      <GradientStop Color="#FFF6EEDD" Offset="0.5"/>
      <GradientStop Color="#FFD9C4A6" Offset="1"/>
    </LinearGradientBrush>

    <Style x:Key="Label" TargetType="TextBlock">
      <Setter Property="FontFamily" Value="Bahnschrift SemiBold, Segoe UI"/>
      <Setter Property="FontSize" Value="11"/>
      <Setter Property="Foreground" Value="#FFF2A33F"/>
      <Setter Property="Margin" Value="0,0,0,6"/>
    </Style>

    <Style x:Key="Chrome" TargetType="Button">
      <Setter Property="Width" Value="44"/>
      <Setter Property="Height" Value="34"/>
      <Setter Property="Foreground" Value="#CCFFFFFF"/>
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border Background="{TemplateBinding Background}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
      <Style.Triggers>
        <Trigger Property="IsMouseOver" Value="True"><Setter Property="Background" Value="#22FFFFFF"/></Trigger>
      </Style.Triggers>
    </Style>
    <Style x:Key="ChromeClose" TargetType="Button" BasedOn="{StaticResource Chrome}">
      <Style.Triggers>
        <Trigger Property="IsMouseOver" Value="True"><Setter Property="Background" Value="#FFE81123"/></Trigger>
      </Style.Triggers>
    </Style>

    <Style x:Key="Ghost" TargetType="Button">
      <Setter Property="Foreground" Value="#FFF2A33F"/>
      <Setter Property="Background" Value="#14F2A33F"/>
      <Setter Property="BorderBrush" Value="#66F2A33F"/>
      <Setter Property="FontFamily" Value="Bahnschrift SemiBold, Segoe UI"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Padding" Value="14,0"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="1" CornerRadius="6" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
      <Style.Triggers>
        <Trigger Property="IsMouseOver" Value="True"><Setter Property="Background" Value="#33F2A33F"/></Trigger>
        <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.4"/></Trigger>
      </Style.Triggers>
    </Style>

    <Style x:Key="Link" TargetType="Button">
      <Setter Property="Foreground" Value="#99FFFFFF"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Margin" Value="0,0,18,0"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border Background="Transparent"><ContentPresenter/></Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
      <Style.Triggers>
        <Trigger Property="IsMouseOver" Value="True"><Setter Property="Foreground" Value="#FFF2A33F"/></Trigger>
        <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.4"/></Trigger>
      </Style.Triggers>
    </Style>

    <Style x:Key="Play" TargetType="Button">
      <Setter Property="Foreground" Value="#FFF6EEDD"/>
      <Setter Property="FontFamily" Value="Impact, Arial Black"/>
      <Setter Property="FontSize" Value="34"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="RenderTransformOrigin" Value="0.5,0.5"/>
      <Setter Property="RenderTransform"><Setter.Value><ScaleTransform/></Setter.Value></Setter>
      <Setter Property="Effect"><Setter.Value><DropShadowEffect Color="#FFE5232A" BlurRadius="20" ShadowDepth="0" Opacity="0.6"/></Setter.Value></Setter>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border CornerRadius="10" BorderThickness="2" BorderBrush="#FFF7B955" Background="{StaticResource RedBrush}">
              <Grid>
                <Border CornerRadius="8,8,30,30" Height="22" VerticalAlignment="Top" Margin="4,3,4,0" Background="#40FFFFFF"/>
                <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
              </Grid>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
      <Style.Triggers>
        <Trigger Property="IsMouseOver" Value="True">
          <Setter Property="Effect"><Setter.Value><DropShadowEffect Color="#FFFF3B2F" BlurRadius="36" ShadowDepth="0" Opacity="0.95"/></Setter.Value></Setter>
        </Trigger>
        <Trigger Property="IsPressed" Value="True">
          <Setter Property="RenderTransform"><Setter.Value><ScaleTransform ScaleX="0.98" ScaleY="0.96"/></Setter.Value></Setter>
        </Trigger>
        <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.45"/></Trigger>
      </Style.Triggers>
    </Style>

    <Style x:Key="Mode" TargetType="RadioButton">
      <Setter Property="Foreground" Value="#FFF2A33F"/>
      <Setter Property="FontFamily" Value="Bahnschrift SemiBold, Segoe UI"/>
      <Setter Property="FontSize" Value="15"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="GroupName" Value="mode"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="b" CornerRadius="6" BorderThickness="1" BorderBrush="#55F2A33F" Background="#14F2A33F" Padding="0,9" Margin="3,0">
              <ContentPresenter HorizontalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#2EF2A33F"/></Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="b" Property="Background" Value="{StaticResource RedBrush}"/>
                <Setter TargetName="b" Property="BorderBrush" Value="#FFF7B955"/>
                <Setter Property="Foreground" Value="#FFF6EEDD"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.5"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Check" TargetType="CheckBox">
      <Setter Property="Foreground" Value="#DDFFFFFF"/>
      <Setter Property="FontSize" Value="12.5"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <StackPanel Orientation="Horizontal" Background="Transparent">
              <Border x:Name="box" Width="18" Height="18" CornerRadius="4" BorderThickness="1.5" BorderBrush="#AAF2A33F" Background="#11F2A33F">
                <Path x:Name="tick" Data="M 3,8.5 L 6.5,12 L 13,4.5" Stroke="#FFF6EEDD" StrokeThickness="2.2" Visibility="Collapsed"/>
              </Border>
              <ContentPresenter Margin="8,0,0,0" VerticalAlignment="Center"/>
            </StackPanel>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="box" Property="Background" Value="#FFE5232A"/>
                <Setter TargetName="tick" Property="Visibility" Value="Visible"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Bar" TargetType="ProgressBar">
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ProgressBar">
            <Grid>
              <Border x:Name="PART_Track" CornerRadius="3" Background="#22FFFFFF"/>
              <Border x:Name="PART_Indicator" CornerRadius="3" HorizontalAlignment="Left">
                <Border.Background>
                  <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                    <GradientStop Color="#FFA3121A" Offset="0"/>
                    <GradientStop Color="#FFE5232A" Offset="0.6"/>
                    <GradientStop Color="#FFF2A33F" Offset="1"/>
                  </LinearGradientBrush>
                </Border.Background>
              </Border>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Settings page controls -->
    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="8"/>
      <Setter Property="MinWidth" Value="8"/>
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Track x:Name="PART_Track" IsDirectionReversed="True">
              <Track.Thumb>
                <Thumb>
                  <Thumb.Template>
                    <ControlTemplate TargetType="Thumb"><Border CornerRadius="4" Background="#55F2A33F" Margin="1,0"/></ControlTemplate>
                  </Thumb.Template>
                </Thumb>
              </Track.Thumb>
            </Track>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="ComboItem" TargetType="ComboBoxItem">
      <Setter Property="Foreground" Value="#E6FFFFFF"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ComboBoxItem">
            <Border x:Name="b" Padding="10,6" Background="Transparent"><ContentPresenter/></Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsHighlighted" Value="True"><Setter TargetName="b" Property="Background" Value="#33F2A33F"/></Trigger>
              <Trigger Property="IsSelected" Value="True"><Setter Property="Foreground" Value="#FFF2A33F"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="DarkCombo" TargetType="ComboBox">
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="FontSize" Value="12.5"/>
      <Setter Property="Height" Value="32"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="ItemContainerStyle" Value="{StaticResource ComboItem}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ComboBox">
            <Grid>
              <ToggleButton Focusable="False" ClickMode="Press"
                            IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}">
                <ToggleButton.Template>
                  <ControlTemplate TargetType="ToggleButton">
                    <Border x:Name="bd" CornerRadius="6" Background="#14FFFFFF" BorderBrush="#40F2A33F" BorderThickness="1">
                      <Path HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,11,0" Data="M 0,0 L 4,4 L 8,0" Stroke="#FFF2A33F" StrokeThickness="1.6"/>
                    </Border>
                    <ControlTemplate.Triggers>
                      <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="BorderBrush" Value="#FFF2A33F"/></Trigger>
                    </ControlTemplate.Triggers>
                  </ControlTemplate>
                </ToggleButton.Template>
              </ToggleButton>
              <ContentPresenter IsHitTestVisible="False" Margin="11,0,28,0" VerticalAlignment="Center" Content="{TemplateBinding SelectionBoxItem}"/>
              <Popup IsOpen="{TemplateBinding IsDropDownOpen}" Placement="Bottom" AllowsTransparency="True" Focusable="False" PopupAnimation="Fade">
                <Border Background="#FF1D0C0C" BorderBrush="#77F2A33F" BorderThickness="1" CornerRadius="6" Margin="0,3,0,0" Padding="0,4"
                        MinWidth="{Binding ActualWidth, RelativeSource={RelativeSource TemplatedParent}}" MaxHeight="300">
                  <ScrollViewer VerticalScrollBarVisibility="Auto"><ItemsPresenter/></ScrollViewer>
                </Border>
              </Popup>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="DarkText" TargetType="TextBox">
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="CaretBrush" Value="#FFF2A33F"/>
      <Setter Property="SelectionBrush" Value="#FFF2A33F"/>
      <Setter Property="FontSize" Value="12.5"/>
      <Setter Property="Height" Value="32"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TextBox">
            <Border x:Name="bd" CornerRadius="6" Background="#14FFFFFF" BorderBrush="#40F2A33F" BorderThickness="1">
              <ScrollViewer x:Name="PART_ContentHost" Margin="9,0" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="bd" Property="BorderBrush" Value="#FFF2A33F"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="NavItem" TargetType="ListBoxItem">
      <Setter Property="Foreground" Value="#CCFFFFFF"/>
      <Setter Property="FontFamily" Value="Bahnschrift SemiBold, Segoe UI"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ListBoxItem">
            <Border x:Name="b" CornerRadius="0,6,6,0" Padding="12,9" Margin="0,0,0,3" Background="Transparent" BorderThickness="3,0,0,0" BorderBrush="Transparent">
              <ContentPresenter/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#14F2A33F"/></Trigger>
              <Trigger Property="IsSelected" Value="True">
                <Setter TargetName="b" Property="Background" Value="#26F2A33F"/>
                <Setter TargetName="b" Property="BorderBrush" Value="#FFF2A33F"/>
                <Setter Property="Foreground" Value="#FFF2A33F"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Three talon claws: thick base, hooked to a point. -->
    <Geometry x:Key="Talons">M 0,0 L 13,0 C 27,14 30,36 22,60 C 22,40 15,18 0,0 Z M 22,-6 L 35,-6 C 50,10 53,36 44,64 C 44,42 37,16 22,-6 Z M 44,0 L 57,0 C 71,14 74,36 66,60 C 66,40 59,18 44,0 Z</Geometry>
  </Window.Resources>

  <Border CornerRadius="14" Background="#FF0E0707" BorderBrush="#77F2A33F" BorderThickness="1">
    <Grid>
      <Grid.Clip><RectangleGeometry Rect="0,0,958,598" RadiusX="13" RadiusY="13"/></Grid.Clip>

      <!-- ===== Sunset city art ===== -->
      <Canvas IsHitTestVisible="False">
        <Rectangle Width="960" Height="600">
          <Rectangle.Fill>
            <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
              <GradientStop Color="#FF120606" Offset="0"/>
              <GradientStop Color="#FF3D0A0E" Offset="0.30"/>
              <GradientStop Color="#FF8C1418" Offset="0.56"/>
              <GradientStop Color="#FFE5362B" Offset="0.76"/>
              <GradientStop Color="#FFF2A33F" Offset="0.90"/>
            </LinearGradientBrush>
          </Rectangle.Fill>
        </Rectangle>
        <!-- stars -->
        <Path Fill="#AAFFFFFF" Data="M 520,70 h2 v2 h-2 Z M 610,40 h2 v2 h-2 Z M 700,95 h1.5 v1.5 h-1.5 Z M 790,58 h2 v2 h-2 Z M 905,120 h1.5 v1.5 h-1.5 Z M 560,140 h1.5 v1.5 h-1.5 Z M 655,170 h1.5 v1.5 h-1.5 Z M 880,30 h2 v2 h-2 Z"/>
        <!-- sun glow + striped sun -->
        <Ellipse x:Name="Glow" Canvas.Left="520" Canvas.Top="160" Width="440" Height="440" Opacity="0.6">
          <Ellipse.Fill>
            <RadialGradientBrush>
              <GradientStop Color="#99F5763A" Offset="0"/>
              <GradientStop Color="#00E5232A" Offset="1"/>
            </RadialGradientBrush>
          </Ellipse.Fill>
          <Ellipse.Triggers>
            <EventTrigger RoutedEvent="Loaded">
              <BeginStoryboard>
                <Storyboard RepeatBehavior="Forever" AutoReverse="True">
                  <DoubleAnimation Storyboard.TargetProperty="Opacity" From="0.45" To="0.85" Duration="0:0:3"/>
                </Storyboard>
              </BeginStoryboard>
            </EventTrigger>
          </Ellipse.Triggers>
        </Ellipse>
        <Ellipse Canvas.Left="600" Canvas.Top="240" Width="280" Height="280">
          <Ellipse.Fill>
            <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
              <GradientStop Color="#FFF6EEDD" Offset="0"/>
              <GradientStop Color="#FFF2A33F" Offset="0.45"/>
              <GradientStop Color="#FFE5232A" Offset="1"/>
            </LinearGradientBrush>
          </Ellipse.Fill>
          <Ellipse.OpacityMask>
            <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
              <GradientStop Color="Black" Offset="0"/>     <GradientStop Color="Black" Offset="0.52"/>
              <GradientStop Color="Transparent" Offset="0.52"/><GradientStop Color="Transparent" Offset="0.55"/>
              <GradientStop Color="Black" Offset="0.55"/>  <GradientStop Color="Black" Offset="0.63"/>
              <GradientStop Color="Transparent" Offset="0.63"/><GradientStop Color="Transparent" Offset="0.67"/>
              <GradientStop Color="Black" Offset="0.67"/>  <GradientStop Color="Black" Offset="0.74"/>
              <GradientStop Color="Transparent" Offset="0.74"/><GradientStop Color="Transparent" Offset="0.79"/>
              <GradientStop Color="Black" Offset="0.79"/>  <GradientStop Color="Black" Offset="0.85"/>
              <GradientStop Color="Transparent" Offset="0.85"/><GradientStop Color="Transparent" Offset="0.91"/>
              <GradientStop Color="Black" Offset="0.91"/>  <GradientStop Color="Black" Offset="1"/>
            </LinearGradientBrush>
          </Ellipse.OpacityMask>
        </Ellipse>
        <!-- talon slashes through the sun -->
        <Canvas Canvas.Left="596" Canvas.Top="250">
          <Canvas.RenderTransform><RotateTransform Angle="-34"/></Canvas.RenderTransform>
          <Canvas.Effect><DropShadowEffect Color="#FFE5232A" BlurRadius="18" ShadowDepth="0" Opacity="0.9"/></Canvas.Effect>
          <Path Canvas.Left="0"   Canvas.Top="30" Fill="{StaticResource ClawBrush}" Data="M 0,0 C 46,120 52,250 26,380 C 70,250 62,120 0,0 Z"/>
          <Path Canvas.Left="62"  Canvas.Top="0"  Fill="{StaticResource ClawBrush}" Data="M 0,0 C 46,130 54,270 28,410 C 72,270 64,130 0,0 Z"/>
          <Path Canvas.Left="124" Canvas.Top="30" Fill="{StaticResource ClawBrush}" Data="M 0,0 C 46,120 52,250 26,380 C 70,250 62,120 0,0 Z"/>
        </Canvas>
        <!-- skyline -->
        <Polygon Fill="#FF0C0505" Points="0,600 0,528 50,528 50,500 96,500 96,522 150,522 150,486 190,486 190,470 214,470 214,512 262,512 262,492 310,492 310,520 350,520 350,488 380,488 380,505 410,505 410,470 440,470 440,488 470,488 470,430 498,430 498,412 516,412 516,430 534,430 534,492 568,492 568,456 596,456 596,505 622,505 622,388 636,376 650,388 650,505 676,505 676,466 712,466 712,428 740,428 740,505 766,505 766,446 800,446 800,480 826,480 826,404 844,394 862,404 862,496 896,496 896,462 922,462 922,360 934,334 946,360 946,486 960,486 960,600"/>
        <Path Fill="#FFFFC46B" Opacity="0.55" Data="M 504,420 h3 v4 h-3 Z M 504,432 h3 v4 h-3 Z M 628,400 h3 v4 h-3 Z M 640,420 h3 v4 h-3 Z M 628,444 h3 v4 h-3 Z M 832,416 h3 v4 h-3 Z M 850,432 h3 v4 h-3 Z M 832,456 h3 v4 h-3 Z M 928,372 h3 v4 h-3 Z M 936,396 h3 v4 h-3 Z M 928,420 h3 v4 h-3 Z M 720,440 h3 v4 h-3 Z M 448,480 h3 v4 h-3 Z"/>
        <!-- palms -->
        <Path Fill="#FF0C0505" Data="M 548,600 C 544,540 552,480 566,420 L 572,422 C 559,480 553,540 557,600 Z
              M 569,418 C 540,396 506,398 484,418 C 512,408 540,410 569,426 Z
              M 569,418 C 594,392 628,390 652,406 C 624,402 598,408 571,428 Z
              M 569,418 C 560,390 540,372 514,368 C 540,382 556,398 567,424 Z
              M 569,418 C 584,388 606,372 632,370 C 608,384 588,400 572,424 Z
              M 569,418 C 548,420 528,440 520,466 C 536,444 552,432 570,426 Z
              M 569,418 C 590,422 608,442 614,468 C 600,446 586,434 569,428 Z"/>
        <Path Fill="#FF0C0505" Data="M 900,600 C 898,555 904,512 914,470 L 919,471 C 910,512 905,555 907,600 Z
              M 916,468 C 894,452 868,453 852,468 C 874,460 894,462 916,474 Z
              M 916,468 C 936,450 960,450 976,462 C 954,458 936,462 918,476 Z
              M 916,468 C 910,446 894,434 874,431 C 894,442 906,454 914,474 Z
              M 916,468 C 902,470 888,486 882,504 C 894,488 905,479 917,474 Z"/>
        <!-- readability fade behind the panel -->
        <Rectangle Width="960" Height="600">
          <Rectangle.Fill>
            <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
              <GradientStop Color="#E60E0707" Offset="0"/>
              <GradientStop Color="#990E0707" Offset="0.42"/>
              <GradientStop Color="#000E0707" Offset="0.62"/>
            </LinearGradientBrush>
          </Rectangle.Fill>
        </Rectangle>
      </Canvas>

      <!-- ===== Title bar ===== -->
      <Grid x:Name="TitleBar" Height="38" VerticalAlignment="Top" Background="#01000000">
        <StackPanel Orientation="Horizontal" Margin="18,0,0,0" VerticalAlignment="Center">
          <Image x:Name="TitleIcon" Width="26" Height="26" Margin="0,0,8,0" VerticalAlignment="Center" RenderOptions.BitmapScalingMode="HighQuality"/>
          <TextBlock Text="TALONLAUNCHER" FontFamily="Bahnschrift SemiBold, Segoe UI" FontSize="12" Foreground="#FFF2A33F" VerticalAlignment="Center"/>
          <TextBlock Text="  &#x2022;  for LarpCity" FontSize="12" Foreground="#77FFFFFF" VerticalAlignment="Center"/>
        </StackPanel>
        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
          <Button x:Name="GearBtn" Style="{StaticResource Chrome}" Content="&#xE713;" FontFamily="Segoe MDL2 Assets" FontSize="13" ToolTip="Settings"/>
          <Button x:Name="MinBtn" Style="{StaticResource Chrome}" Content="&#xE921;" FontFamily="Segoe MDL2 Assets" FontSize="10"/>
          <Button x:Name="CloseBtn" Style="{StaticResource ChromeClose}" Content="&#xE8BB;" FontFamily="Segoe MDL2 Assets" FontSize="10"/>
        </StackPanel>
      </Grid>

      <!-- ===== Logo (right) ===== -->
      <StackPanel x:Name="Logo" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,52,44,0" IsHitTestVisible="False">
        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
          <Image x:Name="LogoIcon" Width="92" Height="92" Margin="0,8,14,0" VerticalAlignment="Center" RenderOptions.BitmapScalingMode="HighQuality">
            <Image.Effect><DropShadowEffect Color="Black" BlurRadius="10" ShadowDepth="3" Opacity="0.8"/></Image.Effect>
          </Image>
          <TextBlock Text="TALON" FontFamily="Impact, Arial Black" FontSize="100" Foreground="{StaticResource GoldBrush}">
            <TextBlock.RenderTransform><SkewTransform AngleX="-9"/></TextBlock.RenderTransform>
            <TextBlock.Effect><DropShadowEffect Color="Black" BlurRadius="4" ShadowDepth="5" Opacity="0.9"/></TextBlock.Effect>
          </TextBlock>
        </StackPanel>
        <TextBlock Text="L  A  U  N  C  H  E  R" HorizontalAlignment="Right" Margin="0,-14,6,0"
                   FontFamily="Bahnschrift SemiBold, Segoe UI" FontSize="21" Foreground="White">
          <TextBlock.Effect><DropShadowEffect Color="#FFE5232A" BlurRadius="14" ShadowDepth="0" Opacity="0.9"/></TextBlock.Effect>
        </TextBlock>
      </StackPanel>

      <!-- ===== Control panel (left) ===== -->
      <Border x:Name="MainPanel" Width="420" HorizontalAlignment="Left" Margin="26,52,0,24" CornerRadius="12"
              Background="#D9110808" BorderBrush="#44F2A33F" BorderThickness="1" Padding="24,20,24,18">
        <DockPanel LastChildFill="False">
          <!-- version card -->
          <Grid DockPanel.Dock="Top">
            <StackPanel>
              <TextBlock Text="LARPCITY" Style="{StaticResource Label}"/>
              <TextBlock x:Name="VersionText" Text="..." FontFamily="Bahnschrift SemiBold, Segoe UI" FontSize="22" Foreground="White"/>
              <TextBlock x:Name="LatestText" Text="..." FontSize="12" Foreground="#99FFFFFF" Margin="0,2,0,0"/>
            </StackPanel>
            <Border x:Name="Pill" HorizontalAlignment="Right" VerticalAlignment="Top" CornerRadius="10" Padding="10,3" Background="#33FFFFFF">
              <TextBlock x:Name="PillText" Text="CHECKING" FontFamily="Bahnschrift SemiBold, Segoe UI" FontSize="11" Foreground="White"/>
            </Border>
          </Grid>
          <Rectangle DockPanel.Dock="Top" Height="1" Fill="#33F2A33F" Margin="0,16,0,16"/>

          <!-- game files -->
          <TextBlock DockPanel.Dock="Top" Text="GAME FILES" Style="{StaticResource Label}"/>
          <Grid DockPanel.Dock="Top">
            <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
            <Border CornerRadius="6" Background="#0AFFFFFF" BorderBrush="#22FFFFFF" BorderThickness="1" Padding="10,0" Height="36" Margin="0,0,8,0">
              <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                <Ellipse x:Name="GameDot" Width="8" Height="8" Fill="#FFE5232A" Margin="0,0,9,0"/>
                <TextBlock x:Name="GameDirText" Text="..." Foreground="#DDFFFFFF" FontSize="12" TextTrimming="CharacterEllipsis" MaxWidth="250"/>
              </StackPanel>
            </Border>
            <Button x:Name="BrowseBtn" Grid.Column="1" Style="{StaticResource Ghost}" Content="BROWSE" Height="36"/>
          </Grid>

          <!-- mode -->
          <TextBlock DockPanel.Dock="Top" Text="CONSOLE MODE" Style="{StaticResource Label}" Margin="0,14,0,6"/>
          <UniformGrid DockPanel.Dock="Top" Columns="2" Margin="-3,0">
            <RadioButton x:Name="RadioX" Style="{StaticResource Mode}" Content="SERIES X"/>
            <RadioButton x:Name="RadioS" Style="{StaticResource Mode}" Content="SERIES S"/>
          </UniformGrid>
          <TextBlock DockPanel.Dock="Top" Text="Series S is lighter: best for 6-12 GB VRAM cards." FontSize="11" Foreground="#77FFFFFF" Margin="0,6,0,0"/>

          <!-- save profile: each profile has its own saves folder -->
          <TextBlock DockPanel.Dock="Top" Text="SAVE PROFILE" Style="{StaticResource Label}" Margin="0,14,0,6"/>
          <Grid DockPanel.Dock="Top">
            <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
            <ComboBox x:Name="ProfileCombo" Style="{StaticResource DarkCombo}" Height="32"/>
            <TextBox x:Name="ProfileNameBox" Style="{StaticResource DarkText}" Height="32" MaxLength="32" Visibility="Collapsed"
                     ToolTip="Name of the new profile. Enter creates it, Esc cancels."/>
            <Button x:Name="ProfileNewBtn" Grid.Column="1" Style="{StaticResource Ghost}" Content="NEW" Height="32" Margin="8,0,0,0"
                    ToolTip="Make a new profile with fresh saves"/>
            <Button x:Name="ProfileDelBtn" Grid.Column="2" Style="{StaticResource Ghost}" Content="DELETE" Height="32" Margin="6,0,0,0"
                    ToolTip="Delete this profile (its saves go to the Recycle Bin)"/>
          </Grid>

          <Grid DockPanel.Dock="Top" Margin="0,12,0,0">
            <CheckBox x:Name="IntroCheck" Style="{StaticResource Check}" Content="Play the intro video" VerticalAlignment="Center"/>
            <Button x:Name="UpdateBtn" Style="{StaticResource Ghost}" Content="UPDATE" Height="30" HorizontalAlignment="Right" Visibility="Collapsed"
                    Foreground="#FF1A0E00" Background="#FFFF8A1F" BorderBrush="#FFFFC27A"/>
          </Grid>

          <!-- bottom: links, status, play -->
          <WrapPanel DockPanel.Dock="Bottom" Margin="0,12,0,0">
            <Button x:Name="GitHubLink" Style="{StaticResource Link}" Content="LarpCity GitHub" ToolTip="github.com/larpcity/larp"/>
            <Button x:Name="LauncherGitHubLink" Style="{StaticResource Link}" Content="TalonLauncher GitHub" ToolTip="github.com/TalonEye/TalonLauncher"/>
          </WrapPanel>
          <TextBlock DockPanel.Dock="Bottom" x:Name="StatusText" Text="" FontSize="11.5" Foreground="#BBFFFFFF" Margin="0,6,0,0" TextTrimming="CharacterEllipsis"/>
          <ProgressBar DockPanel.Dock="Bottom" x:Name="Progress" Style="{StaticResource Bar}" Height="6" Minimum="0" Maximum="100" Value="0" Margin="0,12,0,0" Visibility="Hidden"/>
          <Button DockPanel.Dock="Bottom" x:Name="PlayBtn" Style="{StaticResource Play}" Content="PLAY" Height="58"/>
        </DockPanel>
      </Border>

      <!-- ===== Settings page ===== -->
      <Grid x:Name="SettingsPage" Margin="0,38,0,0" Visibility="Collapsed" Background="#F40E0707">
        <Grid.RowDefinitions>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="*"/>
          <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <!-- header: title + presets -->
        <DockPanel Margin="28,6,28,0">
          <StackPanel DockPanel.Dock="Left" VerticalAlignment="Center">
            <TextBlock Text="SETTINGS" FontFamily="Impact, Arial Black" FontSize="40" Foreground="{StaticResource GoldBrush}">
              <TextBlock.RenderTransform><SkewTransform AngleX="-9"/></TextBlock.RenderTransform>
              <TextBlock.Effect><DropShadowEffect Color="Black" BlurRadius="3" ShadowDepth="3" Opacity="0.9"/></TextBlock.Effect>
            </TextBlock>
            <TextBlock x:Name="SettingsSub" Text="Every LarpCity option in one place" FontSize="11.5" Foreground="#88FFFFFF" Margin="2,-2,0,0"/>
          </StackPanel>
          <StackPanel x:Name="PresetPanel" DockPanel.Dock="Right" HorizontalAlignment="Right" VerticalAlignment="Center">
            <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
              <TextBlock Text="QUALITY PRESET" Style="{StaticResource Label}" VerticalAlignment="Center" Margin="0,0,10,0"/>
              <TextBlock x:Name="PresetState" Text="CUSTOM" FontFamily="Bahnschrift SemiBold, Segoe UI" FontSize="11" Foreground="#FFE5232A" VerticalAlignment="Center" Margin="0,0,0,6"/>
            </StackPanel>
            <StackPanel Orientation="Horizontal">
              <RadioButton x:Name="PresetDefault" Style="{StaticResource Mode}" GroupName="preset" Width="98">
                <StackPanel><TextBlock Text="DEFAULT" HorizontalAlignment="Center"/><TextBlock Text="Game's own" FontFamily="Segoe UI" FontSize="10" Opacity="0.75" HorizontalAlignment="Center"/></StackPanel>
              </RadioButton>
              <RadioButton x:Name="PresetLow" Style="{StaticResource Mode}" GroupName="preset" Width="98">
                <StackPanel><TextBlock Text="LOW" HorizontalAlignment="Center"/><TextBlock Text="Older GPUs" FontFamily="Segoe UI" FontSize="10" Opacity="0.75" HorizontalAlignment="Center"/></StackPanel>
              </RadioButton>
              <RadioButton x:Name="PresetMid" Style="{StaticResource Mode}" GroupName="preset" Width="98">
                <StackPanel><TextBlock Text="MID" HorizontalAlignment="Center"/><TextBlock Text="Balanced" FontFamily="Segoe UI" FontSize="10" Opacity="0.75" HorizontalAlignment="Center"/></StackPanel>
              </RadioButton>
              <RadioButton x:Name="PresetHigh" Style="{StaticResource Mode}" GroupName="preset" Width="98">
                <StackPanel><TextBlock Text="HIGH" HorizontalAlignment="Center"/><TextBlock Text="Sharper, farther" FontFamily="Segoe UI" FontSize="10" Opacity="0.75" HorizontalAlignment="Center"/></StackPanel>
              </RadioButton>
              <RadioButton x:Name="PresetMax" Style="{StaticResource Mode}" GroupName="preset" Width="98">
                <StackPanel><TextBlock Text="MAX" HorizontalAlignment="Center"/><TextBlock Text="Everything up" FontFamily="Segoe UI" FontSize="10" Opacity="0.75" HorizontalAlignment="Center"/></StackPanel>
              </RadioButton>
            </StackPanel>
          </StackPanel>
        </DockPanel>

        <!-- launcher tools: usable before LarpCity is installed -->
        <Border Grid.Row="1" Margin="28,14,28,0" CornerRadius="10" Background="#C0140A0A" BorderBrush="#33F2A33F" BorderThickness="1" Padding="16,10">
          <DockPanel>
            <TextBlock Text="LAUNCHER" Style="{StaticResource Label}" VerticalAlignment="Center" Margin="0,0,16,0"/>
            <Button x:Name="ImportLink" Style="{StaticResource Ghost}" Content="IMPORT SAVES" Height="32" Margin="0,0,8,0" ToolTip="Copy saves (and optionally the shader cache) from an older Larp folder"/>
            <Button x:Name="FolderLink" Style="{StaticResource Ghost}" Content="LARP FOLDER" Height="32" Margin="0,0,8,0" ToolTip="Open the Larp folder in Explorer"/>
            <Button x:Name="LogLink" Style="{StaticResource Ghost}" Content="LOG" Height="32" Margin="0,0,8,0" ToolTip="Open the game's play log"/>
            <Button x:Name="ShortcutLink" Style="{StaticResource Ghost}" Content="CREATE SHORTCUT" Height="32" Margin="0,0,12,0" ToolTip="Add TalonLauncher to the desktop or Start menu"/>
            <TextBlock x:Name="ToolsStatus" Text="" FontSize="11.5" Foreground="#BBFFFFFF" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
          </DockPanel>
        </Border>

        <!-- shown in place of the settings until LarpCity is installed -->
        <Border x:Name="SettingsEmpty" Grid.Row="2" Margin="28,14,28,0" CornerRadius="10" Background="#C0140A0A" BorderBrush="#33F2A33F" BorderThickness="1" Visibility="Collapsed">
          <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center">
            <TextBlock Text="LARPCITY IS NOT INSTALLED YET" FontFamily="Bahnschrift SemiBold, Segoe UI" FontSize="16" Foreground="#FFF2A33F" HorizontalAlignment="Center"/>
            <TextBlock Text="Its settings appear here once it is installed: go back and press INSTALL &amp; PLAY." FontSize="12.5" Foreground="#99FFFFFF" Margin="0,6,0,0" HorizontalAlignment="Center"/>
          </StackPanel>
        </Border>

        <!-- body: categories + rows -->
        <Grid x:Name="SettingsBody" Grid.Row="2" Margin="28,14,28,0">
          <Grid.ColumnDefinitions><ColumnDefinition Width="210"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
          <DockPanel Margin="0,0,16,0">
            <Grid DockPanel.Dock="Top" Margin="0,0,0,10">
              <TextBox x:Name="SearchBox" Style="{StaticResource DarkText}"/>
              <TextBlock x:Name="SearchHint" Text="Search settings..." IsHitTestVisible="False" Foreground="#66FFFFFF" FontSize="12.5" Margin="11,0,0,0" VerticalAlignment="Center"/>
            </Grid>
            <ListBox x:Name="NavList" Background="Transparent" BorderThickness="0" ItemContainerStyle="{StaticResource NavItem}"
                     ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
          </DockPanel>
          <Border Grid.Column="1" CornerRadius="10" Background="#C0140A0A" BorderBrush="#33F2A33F" BorderThickness="1" Padding="20,4,8,4">
            <ScrollViewer x:Name="RowsScroll" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="0,0,10,0">
              <StackPanel x:Name="RowsPanel"/>
            </ScrollViewer>
          </Border>
        </Grid>

        <!-- footer -->
        <DockPanel Grid.Row="3" Margin="28,12,28,18">
          <StackPanel DockPanel.Dock="Right" Orientation="Horizontal">
            <Button x:Name="SettingsBack" Style="{StaticResource Ghost}" Content="BACK" Height="42" Width="110" Margin="0,0,12,0"/>
            <Button x:Name="SettingsSave" Style="{StaticResource Play}" Content="SAVE" FontSize="22" Height="42" Width="150"/>
          </StackPanel>
          <StackPanel VerticalAlignment="Center">
            <TextBlock x:Name="DirtyText" Text="" FontFamily="Bahnschrift SemiBold, Segoe UI" FontSize="12.5" Foreground="#FFF2A33F"/>
            <TextBlock x:Name="SettingsNote" Text="Saved settings apply the next time you press PLAY. In game, F10 opens Larp's own menu." FontSize="11" Foreground="#77FFFFFF" Margin="0,2,0,0"/>
          </StackPanel>
        </DockPanel>
      </Grid>
    </Grid>
  </Border>
</Window>
'@

$win = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$ui = @{}
foreach ($n in $xaml.SelectNodes('//*')) {
    $name = $n.GetAttribute('Name', 'http://schemas.microsoft.com/winfx/2006/xaml')
    if ($name) { $ui[$name] = $win.FindName($name) }
}
$brush = New-Object Windows.Media.BrushConverter
function Get-Brush($hex) { $brush.ConvertFromString($hex) }

function New-TalonIcon {
    $dv = New-Object Windows.Media.DrawingVisual
    $dc = $dv.RenderOpen()
    $gold = New-Object Windows.Media.LinearGradientBrush ([Windows.Media.Color]::FromRgb(0xFF, 0xE0, 0x8A)), ([Windows.Media.Color]::FromRgb(0xE0, 0x76, 0x1A)), 90
    $dc.DrawEllipse((Get-Brush '#FF1A0A2A'), (New-Object Windows.Media.Pen $gold, 3), (New-Object Windows.Point 32, 32), 29, 29)
    $g = $win.FindResource('Talons').Clone()
    $g.Transform = New-Object Windows.Media.MatrixTransform 0.52, 0, 0, 0.52, 17, 16
    $dc.DrawGeometry($gold, $null, $g)
    $dc.Close()
    $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap 64, 64, 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
    $bmp.Render($dv)
    $bmp
}
# The app's icon: TalonLauncher.png beside this script. The main screen's logo keeps the eye, TalonLogo.png.
# The drawn talon icon stands in for either if it is missing.
function Get-TalonImage($name) {
    $file = Join-Path $root $name
    if (-not (Test-Path $file)) { return $null }
    try {
        $img = New-Object Windows.Media.Imaging.BitmapImage
        $img.BeginInit()
        $img.CacheOption = [Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $img.UriSource = New-Object Uri $file
        $img.EndInit()
        $img.Freeze()
        $img
    } catch { $null }
}
$drawnIcon = $null
$talonImage = Get-TalonImage 'TalonLauncher.png'
if (-not $talonImage) { $drawnIcon = New-TalonIcon; $talonImage = $drawnIcon }
$win.Icon = $talonImage
$ui.TitleIcon.Source = $talonImage
$logoImage = Get-TalonImage 'TalonLogo.png'
if (-not $logoImage) { if (-not $drawnIcon) { $drawnIcon = New-TalonIcon }; $logoImage = $drawnIcon }
$ui.LogoIcon.Source = $logoImage
# The window and taskbar icon from TalonLauncher.ico, whose several sizes stay sharp at taskbar size.
$icoFile = Join-Path $root 'TalonLauncher.ico'
if (Test-Path $icoFile) {
    try { $win.Icon = [Windows.Media.Imaging.BitmapFrame]::Create((New-Object Uri $icoFile)) } catch {}
}

# ============================================================================================= state
function Read-Config {
    $c = @{}
    if (Test-Path $cfgFile) {
        foreach ($l in Get-Content $cfgFile) { if ($l -match '^\s*([^=;#]+?)\s*=\s*(.*?)\s*$') { $c[$Matches[1]] = $Matches[2] } }
    }
    $c
}
function Save-Config { $cfg.GetEnumerator() | Sort-Object Name | ForEach-Object { "$($_.Name) = $($_.Value)" } | Set-Content -Encoding utf8 $cfgFile }

function Test-Installed { Test-Path (Join-Path $larp 'bin\launch.ps1') }
function Get-InstalledVersion {
    if (Test-Path $verFile) { return (Get-Content $verFile -TotalCount 1).Trim() }
    $build = Join-Path $larp 'BUILD.txt'
    if ((Test-Path $build) -and ((Get-Content $build -TotalCount 1) -match '(v\d+(\.\d+)+)')) { return $Matches[1] }
    $null
}
function ConvertTo-Version($tag) {
    if (-not $tag) { return $null }
    $v = $tag -replace '^[vV]', '' -replace '[^0-9.].*$', ''
    try { [version]$v } catch { $null }
}
function Test-GameDir($d) { $d -and (Test-Path -LiteralPath (Join-Path $d $GameExe)) }
function Get-GameDir {
    $f = Join-Path $larp 'game-dir.txt'
    if (Test-Path $f) { $d = (Get-Content $f -TotalCount 1).Trim(); if (Test-GameDir $d) { return $d } }
    if (Test-GameDir $cfg['game_dir']) { return $cfg['game_dir'] }
    $null
}
function Set-GameDir($d) {
    $cfg['game_dir'] = $d; Save-Config
    if (Test-Path $larp) { $d | Set-Content -Encoding utf8 (Join-Path $larp 'game-dir.txt') }
}
function Test-UpdateReady {
    if (-not (Test-Installed) -or -not $state.Release) { return $false }
    $l = ConvertTo-Version $state.Release.tag_name; $h = ConvertTo-Version (Get-InstalledVersion)
    (-not $h) -or ($l -and $l -gt $h)
}

$cfg   = Read-Config
$state = @{ Check = 'checking'; Release = $null }
$sync  = [hashtable]::Synchronized(@{})
$script:job  = $null
$script:game = $null

function Show-Message($text, $buttons = 'OK', $icon = 'Information') {
    [System.Windows.MessageBox]::Show($win, $text, 'TalonLauncher', $buttons, $icon)
}
# Also shown in the settings page's launcher bar, where Import saves and Create shortcut now live.
function Set-Status($text) { $ui.StatusText.Text = $text; $ui.ToolsStatus.Text = $text }

# ========================================================================================= shortcuts
# Desktop and Start menu shortcuts, offered once on first start, with TalonLauncher.ico as their icon. They open
# TalonLauncher.exe when it is built, else the script through a hidden PowerShell (as TalonLauncher.cmd does).
$shortcutFiles = @{
    Desktop = Join-Path ([Environment]::GetFolderPath('Desktop')) 'TalonLauncher.lnk'
    Start   = Join-Path ([Environment]::GetFolderPath('Programs')) 'TalonLauncher.lnk'
}
function Set-Shortcut($path) {
    $exe = Join-Path $root 'TalonLauncher.exe'
    $sh  = New-Object -ComObject WScript.Shell
    try {
        $lnk = $sh.CreateShortcut($path)
        if (Test-Path $exe) {
            $lnk.TargetPath = $exe; $lnk.Arguments = ''; $lnk.WindowStyle = 1
        } else {
            $lnk.TargetPath = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
            $lnk.Arguments  = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$(Join-Path $root 'TalonLauncher.ps1')`""
            $lnk.WindowStyle = 7   # minimized, so no console shows before it hides
        }
        $lnk.WorkingDirectory = $root
        $lnk.IconLocation = "$icoFile,0"
        $lnk.Description = 'TalonLauncher for LarpCity'
        $lnk.Save()
    } finally { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($sh) }
}
# Asked once on first start; -Force (the Create shortcut link) asks again.
function Request-Shortcuts([switch]$Force) {
    if ($cfg['shortcuts_asked'] -and -not $Force) { return }
    $made = @(); $failed = @()
    foreach ($place in @(@{ Key = 'Desktop'; Ask = 'Create a TalonLauncher shortcut on your desktop?' },
                         @{ Key = 'Start';   Ask = 'Add TalonLauncher to your Start menu?' })) {
        if ((Show-Message $place.Ask 'YesNo' 'Question') -ne 'Yes') { continue }
        try { Set-Shortcut $shortcutFiles[$place.Key]; $made += @{ Desktop = 'desktop'; Start = 'Start menu' }[$place.Key] }
        catch { $failed += "$($place.Key): $($_.Exception.Message)" }
    }
    $cfg['shortcuts_asked'] = '1'; Save-Config
    if ($failed) { Show-Message ("Could not create a shortcut:`n" + ($failed -join "`n")) 'OK' 'Warning' | Out-Null }
    elseif ($made) { Set-Status "Shortcut created: $($made -join ' and ')." }
    elseif ($Force) { Set-Status 'No shortcut created.' }
}
# Shortcuts made earlier follow the launcher if its folder moved.
function Update-Shortcuts {
    $sh = New-Object -ComObject WScript.Shell
    try {
        foreach ($p in $shortcutFiles.Values) {
            if (-not (Test-Path -LiteralPath $p)) { continue }
            $lnk = $sh.CreateShortcut($p)
            if ($lnk.WorkingDirectory -ne $root -and $lnk.Description -eq 'TalonLauncher for LarpCity') { Set-Shortcut $p }
        }
    } catch {} finally { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($sh) }
}

function Update-View {
    $inst = Test-Installed
    $ver = Get-InstalledVersion
    $ui.VersionText.Text = if ($inst) { "LarpCity $ver" } else { 'Not installed yet' }
    $ui.LatestText.Text = switch ($state.Check) {
        'checking' { 'Checking GitHub for the latest release...' }
        'offline'  { 'GitHub unreachable: you can still play offline' }
        default    { "Latest on GitHub: $($state.Release.tag_name)" }
    }
    $upd = Test-UpdateReady
    $pill = if (-not $inst) { 'NOT INSTALLED', '#FFE5232A', 'White' }
        elseif ($upd) { 'UPDATE READY', '#FFFF8A1F', '#FF1A0E00' }
        elseif ($state.Check -eq 'checking') { 'CHECKING', '#33FFFFFF', 'White' }
        elseif ($state.Check -eq 'offline') { 'OFFLINE', '#33FFFFFF', 'White' }
        else { 'UP TO DATE', '#FF2BD47A', '#FF04210F' }
    $ui.PillText.Text = $pill[0]; $ui.Pill.Background = Get-Brush $pill[1]; $ui.PillText.Foreground = Get-Brush $pill[2]
    $ui.UpdateBtn.Visibility = if ($upd) { 'Visible' } else { 'Collapsed' }
    if ($upd) { $ui.UpdateBtn.Content = "UPDATE TO $($state.Release.tag_name)" }
    if (-not $script:game) { $ui.PlayBtn.Content = if ($inst) { 'PLAY' } else { 'INSTALL & PLAY' } }
    $gd = Get-GameDir
    $ui.GameDirText.Text = if ($gd) { $gd } else { 'Not connected: pick your game folder' }
    $ui.GameDot.Fill = Get-Brush $(if ($gd) { '#FF2BD47A' } else { '#FFE5232A' })
    $ui.GameDirText.ToolTip = $gd
}

function Set-Busy($b) {
    foreach ($k in 'PlayBtn', 'BrowseBtn', 'UpdateBtn', 'ImportLink', 'RadioX', 'RadioS') { $ui[$k].IsEnabled = -not $b }
    $ui.Progress.Visibility = if ($b) { 'Visible' } else { 'Hidden' }
}

# Runs $Work in a background runspace; $sync carries Status / Progress / Result / Error back.
function Start-Work([scriptblock]$Work, [object[]]$ArgList, [scriptblock]$OnDone, [switch]$Quiet) {
    $sync.Status = ''; $sync.Progress = -1; $sync.Result = $null; $sync.Error = $null
    $rs = [runspacefactory]::CreateRunspace(); $rs.Open()
    $rs.SessionStateProxy.SetVariable('sync', $sync)
    $ps = [powershell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript($Work.ToString())
    foreach ($a in $ArgList) { [void]$ps.AddArgument($a) }
    $script:job = @{ PS = $ps; RS = $rs; Handle = $ps.BeginInvoke(); OnDone = $OnDone; Quiet = [bool]$Quiet }
    if (-not $Quiet) { Set-Busy $true; $ui.Progress.Value = 0 }
}

$checkWork = {
    param($repo)
    $ErrorActionPreference = 'Stop'
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $sync.Result = Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest" -TimeoutSec 20 `
            -Headers @{ 'User-Agent' = 'TalonLauncher'; 'Accept' = 'application/vnd.github+json' }
    } catch { $sync.Error = $_.Exception.Message }
}

$installWork = {
    param($tag, $url, $size, $digest, $root, $larp, $keep, $verFile)
    $ErrorActionPreference = 'Stop'
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $dl = Join-Path $root 'downloads'
        New-Item -ItemType Directory -Force $dl | Out-Null
        $zip = Join-Path $dl ([IO.Path]::GetFileName($url))

        Add-Type -AssemblyName System.Net.Http
        $client = New-Object System.Net.Http.HttpClient
        $client.Timeout = [TimeSpan]::FromMinutes(60)
        $client.DefaultRequestHeaders.UserAgent.ParseAdd('TalonLauncher/1.0')
        $sync.Status = "Connecting to GitHub..."
        $resp = $client.GetAsync($url, [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
        [void]$resp.EnsureSuccessStatusCode()
        $in = $resp.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
        $out = [IO.File]::Create($zip)
        try {
            $buf = New-Object byte[] (1MB); $done = 0L; $sw = [Diagnostics.Stopwatch]::StartNew()
            while (($n = $in.Read($buf, 0, $buf.Length)) -gt 0) {
                $out.Write($buf, 0, $n); $done += $n
                $sync.Progress = [int](100 * $done / $size)
                $sync.Status = 'Downloading {0}:  {1:N0} / {2:N0} MB   {3:N1} MB/s' -f $tag, ($done / 1MB), ($size / 1MB), ($done / 1MB / [math]::Max($sw.Elapsed.TotalSeconds, 0.1))
            }
        } finally { $out.Dispose(); $in.Dispose(); $client.Dispose() }
        if ((Get-Item $zip).Length -ne $size) { throw 'The download is incomplete. Try again.' }
        if ($digest -match '^sha256:([0-9a-fA-F]{64})$') {
            $sync.Status = 'Verifying checksum...'
            if ((Get-FileHash $zip -Algorithm SHA256).Hash -ne $Matches[1].ToUpper()) { Remove-Item $zip; throw 'The download does not match GitHub''s checksum. Try again.' }
        }

        $tmp = Join-Path $dl 'extract'
        if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp }
        $tmpFull = [IO.Path]::GetFullPath($tmp + '\')
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $za = [IO.Compression.ZipFile]::OpenRead($zip)
        try {
            $entries = @($za.Entries); $i = 0
            foreach ($e in $entries) {
                $i++
                $sync.Progress = [int](100 * $i / $entries.Count)
                $sync.Status = "Unpacking...  $i / $($entries.Count)"
                $dest = [IO.Path]::GetFullPath((Join-Path $tmp $e.FullName))
                if (-not $dest.StartsWith($tmpFull, [StringComparison]::OrdinalIgnoreCase)) { throw "bad path in zip: $($e.FullName)" }
                if ($e.FullName.EndsWith('/')) { [void][IO.Directory]::CreateDirectory($dest); continue }
                [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
                [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $dest, $true)
            }
        } finally { $za.Dispose() }

        $src = Get-ChildItem $tmp -Recurse -Filter larp.exe | Where-Object { $_.Directory.Name -eq 'bin' } |
            Select-Object -First 1 | ForEach-Object { $_.Directory.Parent.FullName }
        if (-not $src) { throw 'The zip has no Larp\bin\larp.exe.' }
        $build = Join-Path $src 'BUILD.txt'
        if ((Test-Path $build) -and ((Get-Content $build -Raw) -match 'larp\.exe SHA-256:\s*([0-9A-Fa-f]{64})')) {
            if ((Get-FileHash (Join-Path $src 'bin\larp.exe')).Hash -ne $Matches[1].ToUpper()) { throw 'larp.exe does not match BUILD.txt.' }
        }

        $sync.Status = "Installing $tag..."; $sync.Progress = 100
        New-Item -ItemType Directory -Force $larp | Out-Null
        foreach ($item in Get-ChildItem $src -Force) {
            $dest = Join-Path $larp $item.Name
            if ($keep -contains $item.Name -and (Test-Path $dest)) { continue }
            if ($item.PSIsContainer -and (Test-Path $dest)) { Remove-Item -Recurse -Force $dest }
            Copy-Item -Recurse -Force $item.FullName $dest
        }
        $tag | Set-Content -Encoding utf8 $verFile
        Remove-Item -Recurse -Force $dl
        $sync.Result = $tag
    } catch { $sync.Error = $_.Exception.Message }
}

$importWork = {
    param($old, $larp, $withCache)
    $ErrorActionPreference = 'Stop'
    try {
        New-Item -ItemType Directory -Force $larp | Out-Null
        $n = @()
        foreach ($f in 'game-dir.txt', 'options.ini', 'controls.ini') {
            $p = Join-Path $old $f
            if (Test-Path $p) { Copy-Item -Force $p (Join-Path $larp $f); $n += $f }
        }
        if (Test-Path (Join-Path $old 'data')) {
            $sync.Status = 'Copying saves and settings...'
            Copy-Item -Recurse -Force (Join-Path $old 'data') $larp; $n += 'saves'
        }
        if ($withCache -and (Test-Path (Join-Path $old 'cache'))) {
            $sync.Status = 'Copying the shader cache (this can take a while)...'
            Copy-Item -Recurse -Force (Join-Path $old 'cache') $larp; $n += 'shader cache'
        }
        $sync.Result = $n -join ', '
    } catch { $sync.Error = $_.Exception.Message }
}

# ============================================================================================ actions
function Start-Check {
    $state.Check = 'checking'; Update-View
    Start-Work $checkWork @($Repo) -Quiet {
        if ($sync.Error) { $state.Check = 'offline'; $state.Release = $null }
        else { $state.Check = 'ok'; $state.Release = $sync.Result }
        Update-View
        if (Test-UpdateReady) { Set-Status "LarpCity $($state.Release.tag_name) is out. Hit UPDATE: your saves and settings are kept." }
    }
}

function Start-Install([scriptblock]$Then) {
    $r = $state.Release
    $asset = $r.assets | Where-Object { $_.name -match 'windows-FULL\.zip$' } | Select-Object -First 1
    if (-not $asset) { Show-Message "Release $($r.tag_name) has no Windows FULL zip." 'OK' 'Error'; return }
    $script:afterInstall = $Then
    Start-Work $installWork @($r.tag_name, $asset.browser_download_url, [long]$asset.size, [string]$asset.digest, $root, $larp, $keep, $verFile) {
        if ($sync.Error) { Set-Status 'Install failed.'; Show-Message "Install failed:`n$($sync.Error)" 'OK' 'Error'; Update-View; return }
        if ($cfg['game_dir'] -and -not (Test-Path (Join-Path $larp 'game-dir.txt'))) { Set-GameDir $cfg['game_dir'] }
        Set-Status "LarpCity $($sync.Result) installed."
        Update-View
        if ($script:afterInstall) { & $script:afterInstall }
    }
}

function Select-Folder($prompt) {
    $d = New-Object System.Windows.Forms.FolderBrowserDialog
    $d.Description = $prompt
    $d.ShowNewFolderButton = $false
    if ($d.ShowDialog() -eq 'OK') { $d.SelectedPath } else { $null }
}

function Invoke-Browse {
    while ($true) {
        $dir = Select-Folder "Pick your game folder: the one with $GameExe in it."
        if (-not $dir) { return $false }
        if (-not (Test-GameDir $dir)) {
            $hit = Get-ChildItem -LiteralPath $dir -Filter $GameExe -Recurse -Depth 2 -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($hit) { $dir = $hit.DirectoryName }
        }
        if (Test-GameDir $dir) { Set-GameDir $dir; Update-View; Set-Status 'Game files connected.'; return $true }
        if ((Show-Message "There is no $GameExe in:`n$dir`n`nPick another folder?" 'YesNo' 'Warning') -ne 'Yes') { return $false }
    }
}

function Invoke-Play {
    if (-not (Test-Installed)) {
        if (-not $state.Release) { Show-Message 'LarpCity is not installed and GitHub cannot be reached right now. Check your connection and try again.' 'OK' 'Warning'; return }
        Start-Install { Invoke-Play }
        return
    }
    $gd = Get-GameDir
    if (-not $gd) {
        Show-Message "LarpCity contains no game files.`n`nPick the folder of your own copy of the game: the one with $GameExe in it." | Out-Null
        if (-not (Invoke-Browse)) { return }
        $gd = Get-GameDir
    }
    Set-GameDir $gd
    $cfg['console'] = if ($ui.RadioS.IsChecked) { 'series-s' } else { 'series-x' }
    $cfg['intro'] = if ($ui.IntroCheck.IsChecked) { '1' } else { '0' }
    if (-not $cfg['first_run_shown'] -and -not (Test-Path (Join-Path $larp 'cache\*'))) {
        Show-Message ("First start: the game builds its shader cache once. It can take 30-60 minutes on the landing screen " +
            "(progress bar at the top). Let it finish; later starts are fast.`n`nNVIDIA cards: once, from an Administrator " +
            "PowerShell in Larp\bin, run:`n    .\larp.exe nv-profile --mb 2048") | Out-Null
        $cfg['first_run_shown'] = '1'
    }
    Save-Config

    $launch = try { New-LaunchScript } catch { Join-Path $larp 'bin\launch.ps1' }
    # Hidden: larp.exe shares this console and its output already goes to logs\play.log, so only the game window shows.
    $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', ('"{0}"' -f $launch))
    if ($ui.RadioS.IsChecked) { $a += '-SeriesS' }
    if ($ui.IntroCheck.IsChecked) { $a += '-Intro' }
    $script:game = Start-Process powershell -ArgumentList $a -WorkingDirectory $larp -WindowStyle Hidden -PassThru
    $ui.PlayBtn.IsEnabled = $false
    $ui.PlayBtn.Content = 'LOADING...'
    Set-Status "Starting the game as an Xbox Series $(if ($ui.RadioS.IsChecked) { 'S' } else { 'X' }), profile $(Get-ActiveProfile). The launcher closes once its window is open."
    # The timer closes the launcher when the game's window shows (Test-GameWindow).
    $script:gameStarted = Get-Date
    $script:nextWindowCheck = [DateTime]::MinValue
}

# True once the game has a visible window: larp.exe (in this Larp\bin) or the title it runs, started since PLAY.
# Its console is hidden, so a visible main window is the game's own.
function Test-GameWindow {
    $exe = Join-Path $larp 'bin\larp.exe'
    foreach ($p in Get-Process larp, ([IO.Path]::GetFileNameWithoutExtension($GameExe)) -ErrorAction SilentlyContinue) {
        try {
            if ($p.MainWindowHandle -eq [IntPtr]::Zero) { continue }
            if ($p.StartTime -lt $script:gameStarted.AddSeconds(-2)) { continue }
            if ($p.ProcessName -eq 'larp' -and $p.Path -and $p.Path -ne $exe) { continue }
            return $true
        } catch {}
    }
    $false
}

function Invoke-Import {
    $old = Select-Folder 'Pick your OLD Larp folder (the one with series-x.cmd in it).'
    if (-not $old) { return }
    if (-not (Test-Path (Join-Path $old 'bin\launch.ps1'))) { Show-Message "$old does not look like a Larp folder." 'OK' 'Warning'; return }
    if ([IO.Path]::GetFullPath($old).TrimEnd('\') -eq [IO.Path]::GetFullPath($larp).TrimEnd('\')) { return }
    $withCache = $false
    if (Test-Path (Join-Path $old 'cache')) {
        $withCache = (Show-Message 'Copy the shader cache too? It saves the long first start, but it can be several GB.' 'YesNo' 'Question') -eq 'Yes'
    }
    Start-Work $importWork @($old, $larp, $withCache) {
        if ($sync.Error) { Show-Message "Import failed:`n$($sync.Error)" 'OK' 'Error' }
        else { Set-Status "Imported: $($sync.Result)." }
        Update-View
    }
}

# =========================================================================================== settings
# Sources, each `key = value` with `;` comments that are kept on save:
#   settings  Larp\data\<title>\settings.ini   the title's graphics and the layer's options; each key's comment
#             describes it and its values. Larp writes the file once and never adds the keys a newer build
#             has, so the page lists settings.template.ini (made from larp main's SETTINGS table) less what the
#             installed larp.exe does not know, with the file's own entries and values over it
#   menu      Larp\data\<title>\menu_style.ini  the F10 menu's own file: the console and the start options that
#             `larp run` reads (a key left out is the option's first value; Larp removes a key set to it)
#   options   Larp\options.ini                  frame-rate cap, stream budget (read by launch.ps1)
#   controls  Larp\controls.ini                 mouse & keyboard (made from controls.example.ini on save)
#   talon     TalonLauncher.ini (opt_*)         launch switches applied through bin\talon-launch.ps1
$Categories = 'Display & HUD', 'Upscaling & Frame Gen', 'Effects & Quality', 'Shadows & Ray Tracing',
              'Textures & Detail', 'Water', 'Controls', 'System & Launcher'
$OnOff = @{ '0' = 'Off'; '1' = 'On' }

# Old settings.ini keys that Larp reads, and saves again, as their current ones (larp-game RENAMED_KEYS).
$RenamedKeys = @{
    lod_scale = 'object_detail_distance'; tex_lod_scale_global = 'texture_distance_all'
    tex_lod_scale_mat_high = 'texture_distance_high_mat'; tex_lod_scale_mat_med = 'texture_distance_medium_mat'
    tex_lod_scale_mat_low = 'texture_distance_low_mat'; tex_lod_scale_buildings = 'texture_distance_buildings'
    tex_lod_scale_objects = 'texture_distance_objects'; tex_lod_scale_hd = 'texture_distance_hd_models'
    tex_lod_scale_orphan_hd = 'texture_distance_lone_hd'; tex_lod_scale_lod = 'texture_distance_distant'
    tex_lod_scale_slod1 = 'texture_distance_far_1'; tex_lod_scale_slod2 = 'texture_distance_far_2'
    tex_lod_scale_slod3 = 'texture_distance_far_3'; tex_lod_scale_slod4 = 'texture_distance_far_4'
    max_tex_upgrades_per_frame = 'texture_upgrades_a_frame'; decoration_resolution_shift = 'decoration_texture_shift'
    manual_mip_bias = 'texture_level_bias'; ped_max_texture_quality = 'people_texture_limit'
    ped_prop_max_texture_quality = 'people_props_texture_limit'; vehicle_max_texture_quality = 'vehicle_texture_limit'
    weapon_max_texture_quality = 'weapon_texture_limit'
}
# Keys whose comment does not start with a short label.
$LabelFix = @{ preload_threads = 'Shader build threads' }

$ControlsSchema = @(
    @{ K = 'profile'; L = 'Controls profile'; D = 'Classic is the PC default; custom uses your own key bindings in controls.ini.'; V = 'classic', 'modern', 'custom'; Def = 'classic' }
    @{ K = 'sensitivity'; L = 'Mouse sensitivity'; D = 'Mouse look speed.'; V = '0.25', '0.5', '0.75', '1.0', '1.25', '1.5', '2.0', '2.5', '3.0'; Def = '1.0' }
    @{ K = 'ads_sensitivity'; L = 'Aim sensitivity'; D = 'Look speed multiplier while aiming a weapon (1.0 = no change).'; V = '0.25', '0.5', '0.75', '1.0', '1.25', '1.5', '2.0'; Def = '1.0' }
    @{ K = 'invert_y'; L = 'Invert mouse Y'; D = 'Moving the mouse up looks down.'; V = '0', '1'; Def = '0' }
    @{ K = 'wheel_invert'; L = 'Invert mouse wheel'; D = 'Reverses the scroll wheel.'; V = '0', '1'; Def = '0' }
    @{ K = 'vehicle_auto_center'; L = 'Vehicle camera auto-center'; D = 'The camera swings back behind the vehicle after you move the mouse. Off: it stays where you leave it.'; V = '1', '0'; Def = '1'; Auto = $true }
    @{ K = 'keyboard_driving'; L = 'Keyboard driving'; D = 'At the wheel, W / S are gas / brake, A / D steer, Shift / Ctrl lean and Space is the handbrake.'; V = '0', '1'; Def = '1' }
    @{ K = 'lmb_melee'; L = 'Left click punches'; D = 'Unarmed on foot, the left mouse button also punches.'; V = '0', '1'; Def = '0' }
    @{ K = 'wheel_radial_panels'; L = 'Mouse wheel switches wheel panels'; D = 'While a radial wheel is open, the mouse wheel switches its panels (LB / RB).'; V = '0', '1'; Def = '0'; Needs = 'wheel_radial_panels' }
    @{ K = 'walk_scale'; L = 'Walk speed'; D = 'How far the walk key shortens the left stick.'; V = '0.2', '0.3', '0.4', '0.5', '0.6', '0.7'; Def = '0.4' }
    @{ K = 'stick_drag_range'; L = 'Puzzle drag range'; D = 'Mouse distance from the center to a full stick while dragging puzzle pieces.'; V = '100', '200', '400', '800', '1600', '3200'; Def = '400' }
    @{ K = 'flight_mouse'; L = 'Fly with the mouse'; D = 'In the pilot seat, the mouse pitches and rolls instead of turning the camera.'; V = '0', '1'; Def = '0' }
)

# The F10 menu's start options (larp-hle settings/extra.rs STARTS): values as kept, the first the default.
# Env: a variable launch.ps1 sets, which would fix the option; talon-launch.ps1 clears it so this choice counts.
$MenuSchema = @(
    @{ K = 'display_mode'; L = 'Display mode'; D = 'Window or borderless full screen, at once and at every start. Alt+Enter switches it while playing too.'; V = 'windowed', 'borderless'; Cat = 'Display & HUD' }
    @{ K = 'stretch'; L = 'Stretch to the window'; D = 'Fills the whole window with the picture instead of keeping its shape with bars.'; V = '0', '1'; Cat = 'Display & HUD' }
    @{ K = 'perf_overlay'; L = 'Performance panel at start (F9)'; D = 'The size of the performance panel from the start. F9 switches it while playing.'; V = '0', 'mini', '1'; Disp = @{ '0' = 'Off'; mini = 'Small'; '1' = 'Medium' }; Cat = 'Display & HUD' }
    @{ K = 'panel_small_detail'; L = 'Frame time and 1% low'; D = 'Frame time and 1% low after the frame rate on the small panel.'; V = '1', '0'; Cat = 'Display & HUD' }
    @{ K = 'panel_scale'; L = 'Panel size'; D = 'How large the panels and their text are.'; V = '50', '60', '70', '80', '90', '100', '110', '120', '130', '140', '150'; Def = '100'; Disp = 'pct'; Cat = 'Display & HUD' }
    @{ K = 'panel_corner'; L = 'Panel corner'; D = 'The corner the small and medium panels sit in.'; V = 'top-left', 'top-right', 'bottom-left', 'bottom-right'; Cat = 'Display & HUD' }
    @{ K = 'panel_opacity'; L = 'Panel background'; D = 'How solid the background behind the medium and large panels is.'; V = '50', '0', '25', '75', '100'; Disp = 'pct'; Cat = 'Display & HUD' }
    @{ K = 'panel_color'; L = 'Panel color'; D = 'The color of the background behind the panels.'; V = 'black', 'plum', 'graphite', 'navy', 'petrol', 'forest', 'wine', 'violet', 'brown', 'midnight'; Cat = 'Display & HUD' }
    @{ K = 'fg_backend'; L = 'Frame generation pacing'; D = 'What presents and paces the frames DLSS generates: Larp''s own pacer, or NVIDIA Streamline (smoother frame times; needs its DLLs in a streamline folder beside larp.exe).'; V = 'ngx', 'streamline'; Disp = @{ ngx = 'Larp'; streamline = 'Streamline' }; Cat = 'Upscaling & Frame Gen'; Restart = $true }
    @{ K = 'mfg_unlocker'; L = 'MFG Unlocker'; D = 'Loads the multi-frame generation unlocker (winmm.dll in the mfg folder) for cards without DLSS multi-frame generation. Needs NVIDIA Streamline''s files in the streamline folder.'; V = '0', '1'; Cat = 'Upscaling & Frame Gen'; Restart = $true }
    @{ K = 'controls'; L = 'Input mode'; D = 'Which devices are used: auto (gamepad and mouse & keyboard together), mouse & keyboard only, or gamepad only.'; V = 'auto', 'mnk', 'pad'; Disp = @{ auto = 'Auto'; mnk = 'Mouse & keyboard'; pad = 'Gamepad' }; Cat = 'Controls'; Restart = $true }
    @{ K = 'prompts'; L = 'Button prompts'; D = 'Which buttons the game shows: by the pad plugged in (auto), Xbox, PlayStation or keyboard.'; V = 'auto', 'xbox', 'playstation', 'keys'; Disp = @{ auto = 'Auto'; xbox = 'Xbox'; playstation = 'PlayStation'; keys = 'Keyboard' }; Cat = 'Controls'; Env = 'LARP_PROMPTS'; Restart = $true }
    @{ K = 'ds_triggers'; L = 'DualSense adaptive triggers'; D = 'Sends the game''s trigger effects and vibration to a DualSense.'; V = 'auto', '1', '0'; Disp = @{ auto = 'Auto'; '1' = 'On'; '0' = 'Off' }; Cat = 'Controls'; Env = 'LARP_DS_TRIGGERS'; Restart = $true }
    @{ K = 'ds_trigger_strength'; L = 'DualSense trigger strength'; D = 'Scales the strength of the adaptive triggers.'; V = 'strong', 'medium', 'weak', 'off'; Cat = 'Controls' }
    @{ K = 'ds_lightbar'; L = 'DualSense light bar'; D = 'The game''s own light effects, a fixed color, or the light off.'; V = 'dynamic', 'off', 'blue', 'red', 'amber', 'magenta', 'white'; Cat = 'Controls' }
    @{ K = 'ds_haptics'; L = 'DualSense USB haptics'; D = 'Sends the game''s pad haptics to a USB DualSense''s actuators (its speaker stays silent).'; V = 'auto', '1', '0'; Disp = @{ auto = 'Auto'; '1' = 'On'; '0' = 'Off' }; Cat = 'Controls' }
    @{ K = 'haptics_gain'; L = 'DualSense haptics level'; D = 'Gain for USB DualSense haptics.'; V = '8', '0', '4', '6', '10', '12', '14'; Disp = 'db'; Cat = 'Controls' }
    @{ K = 'card_budget'; L = 'VRAM limit (MB)'; D = 'The card memory Larp plans with, where lower than what the system reports: for a card other programs share.'; V = 'default', '4096', '6144', '8192', '10240', '12288'; Cat = 'System & Launcher'; Restart = $true }
    @{ K = 'advisor'; L = 'Start-up hints'; D = 'The advisor''s checks at the start (shader heap, memory clock), written to the log.'; V = '1', '0'; Cat = 'System & Launcher'; Restart = $true }
)

# Larp switches set as environment variables by talon-launch.ps1.
$TalonSchema = @(
    @{ K = 'trainer'; Env = 'LARP_TRAINER'; L = 'Trainer'; D = "Larp's built-in trainer (launch.ps1 turns it on)."; V = 'on', 'off'; Def = 'on' }
    @{ K = 'hdr'; Env = 'LARP_HDR'; L = 'HDR10 output'; D = 'HDR output, for a display Windows has in HDR mode.'; V = 'on', 'off'; Def = 'off'; Unless = 'hdr' }
    @{ K = 'rt_whole'; Env = 'LARP_RT_WHOLE'; L = 'Whole ray-tracing buffers (diagnostics)'; D = 'Makes ray-tracing buffers whole instead of tiled. A diagnostics switch (for frame captures); leave it off unless asked to test it.'; V = 'on', 'off'; Def = 'off' }
    @{ K = 'dred'; Env = 'LARP_D3D12_DRED'; L = 'GPU crash breadcrumbs (diagnostics)'; D = 'On a "device removed" crash, logs the command and the faulting address. Costs some speed.'; V = 'on', 'off'; Def = 'off' }
)

# Preset values: Low, Mid, High, Max. Keys whose values are low / medium / high / ultra follow the
# preset's level on their own; these are the rest. A value the key does not offer is left out.
# Larp's recommendations (docs/recommended-settings.md) never propose ultra performance upscaling or
# 1 screen-space sample (blocky sun shadows).
$PresetMap = @{
    upscaler_mode = 'performance', 'balanced', 'quality', 'native'
    texture_detail = '2 levels down', '1 level down', 'full', 'full'
    object_detail_distance = '0.75', '1', '1.5', '2'
    grass_lod = '0.5', '1', '1.5', '2'
    texture_distance_all = '0.75', '1', '1.5', '2'
    small_cull_threshold = '2', '1', '0.5', '0'
    vehicle_hd_count = '1', '2', '4', '8'
    ssro_sample_count = '2', '2', '4', '8'
    water_reflection_res_x = '256', '512', '1024', '2048'
    water_reflection_res_y = '128', '256', '512', '1024'
    decoration_texture_shift = '2', '1', '0', '0'
    lens_flares_screen_res_div_exponent = '3', '2', '1', '0'
    directional_screen_space_shadow_quality = '0', '1', '2', '3'
    world_height_shadow_quality = '0', '1', '2', '3'
    graphics_quality_preset = '0', '1', '2', '3'
    texture_upgrades_a_frame = '2', '5', '10', '20'
    rt_lod_light_shadows = 'off', 'off', 'on', 'on'
    rt_dynamic_shadows = 'off', 'on', 'on', 'on'
    shadow_long_shadows = 'off', 'off', 'on', 'on'
    shadow_particle_shadows = 'off', 'on', 'on', 'on'
    shadow_alpha_tinted_shadows = 'off', 'on', 'on', 'on'
    tree_tessellation_enabled = 'off', 'off', 'on', 'on'
    water_reflection_ssr = 'off', 'on', 'on', 'on'
    volumetrics_raymarch_resolution_unclamped = 'off', 'off', 'off', 'on'
}
$Levels = 'low', 'medium', 'high', 'ultra'
$PresetNames = 'Default', 'Low', 'Mid', 'High', 'Max'

function Get-TitleDataDir {
    $d = Get-ChildItem (Join-Path $larp 'data') -Directory -ErrorAction SilentlyContinue |
        Where-Object { Test-Path (Join-Path $_.FullName 'settings.ini') } | Select-Object -First 1
    if ($d) { $d.FullName } else { Join-Path $larp 'data\7952987A' }
}

# The installed larp.exe as text, read once per build: a setting is offered only if the exe holds its key
# (and its label, for a settings.ini option), so a template made from a newer Larp never shows what the
# installed one would ignore. Without the exe, everything is offered.
$script:exeText = $null; $script:exeStamp = $null
function Get-LarpText {
    $exe = Join-Path $larp 'bin\larp.exe'
    if (-not (Test-Path $exe)) { return $null }
    $stamp = (Get-Item $exe).LastWriteTimeUtc.Ticks
    if ($script:exeStamp -ne $stamp) {
        $script:exeText = try { [IO.File]::ReadAllText($exe, [Text.Encoding]::GetEncoding(28591)) } catch { $null }
        $script:exeStamp = $stamp
    }
    $script:exeText
}
function Test-LarpKnows([string[]]$texts) {
    $t = Get-LarpText
    if (-not $t) { return $true }
    foreach ($x in $texts) { if ($x -and -not $t.Contains($x)) { return $false } }
    $true
}

function Get-Category($key) {
    switch -Regex ($key) {
        '^(language|resolution|display_mode|hud_|exposure|gamma|sync_interval|first_person|frame_rate|scaling_mode|hdr|fov_)' { return 'Display & HUD' }
        '^(upscaler|frame_generat|reflex|taa$|sharpen_intensity)' { return 'Upscaling & Frame Gen' }
        '^(vignette|film_grain|lens_flares)$' { return 'Effects & Quality' }
        '^water_' { return 'Water' }
        '(shadow|^rt_|^bvh_)' { return 'Shadows & Ray Tracing' }
        '(texture|^decoration|detail_distance|^grass_lod|^small_cull|^vehicle_|^people_|^imposter|^lens_flares_|^pom_)' { return 'Textures & Detail' }
        '(quality|tessellation|^motion_blur|^alpha_transmission|^damage_models|^ssro|^map_msaa|^hair_|^fur_|^volumetrics|^vrs_)' { return 'Effects & Quality' }
        default { return 'System & Launcher' }
    }
}

function Format-Value($v) {
    $map = @{ default = 'Game default'; dlss = 'DLSS'; fsr = 'FSR'; mvfg = 'MVFG'; dittosr = 'DittoSR'; ditto = 'DittoSR'
              on = 'On'; off = 'Off'; '2x' = '2x'; borderless = 'Borderless'; windowed = 'Windowed' }
    if ($map.ContainsKey($v)) { return $map[$v] }
    if ($v -match '^[a-z]') { return $v.Substring(0, 1).ToUpper() + $v.Substring(1) }
    $v
}

function New-Setting($file, $key, $label, $desc, $values, $default, [switch]$Untested, [switch]$Restart, $display, $kind = 'combo', $cat) {
    [pscustomobject]@{
        Id = "$file|$key"; File = $file; Key = $key; Label = $label; Desc = $desc; Values = @($values); Default = $default
        Kind = $kind; Category = $(if ($cat) { $cat } else { Get-Category $key }); Untested = [bool]$Untested; Restart = [bool]$Restart
        Display = $display; Section = ''; Block = @()
    }
}

# A line's value as Larp reads it (settings/file.rs split_value): in double quotes up to the closing quote,
# else up to the first ; or # (where its comment starts). Returns the value and the inline comment.
function Split-IniValue([string]$v) {
    $t = $v.TrimStart()
    if ($t.StartsWith('"')) {
        $rest = $t.Substring(1)
        $qs = @([regex]::Matches($rest, '"') | ForEach-Object { $_.Index })
        $end = $null
        foreach ($q in $qs) { if ($rest.Substring($q + 1).TrimStart() -match '^[;#]') { $end = $q; break } }
        if ($null -eq $end -and $qs.Count -and -not $rest.Substring($qs[-1] + 1).Trim()) { $end = $qs[-1] }
        if ($null -ne $end) {
            $after = $rest.Substring($end + 1); $ci = $after.IndexOfAny([char[]]';#')
            return @{ Value = $rest.Substring(0, $end); Comment = $(if ($ci -ge 0) { $after.Substring($ci).TrimEnd() } else { '' }) }
        }
    }
    $ci = $v.IndexOfAny([char[]]';#')
    if ($ci -ge 0) { @{ Value = $v.Substring(0, $ci).Trim(); Comment = $v.Substring($ci).TrimEnd() } } else { @{ Value = $v.Trim(); Comment = '' } }
}
# A value as Larp's menu writes it: quoted when, written plain, it would not read back as itself.
function Format-IniValue([string]$v) {
    if ($v.IndexOfAny([char[]]';#') -ge 0 -or $v.Trim() -ne $v -or $v.StartsWith('"')) { "`"$v`"" } else { $v }
}

# Reads settings.ini: each key's comment block is "Label. Description" and "Values: a, b, c. Takes effect ...".
function Read-SettingsIni($path) {
    $list = New-Object System.Collections.ArrayList
    $values = @{}
    $section = ''; $block = @()
    foreach ($line in [IO.File]::ReadAllLines($path)) {
        $t = $line.Trim()
        if (-not $t) { $block = @(); continue }
        if ($t -match '^\[(.+)\]$') { $section = $Matches[1]; $block = @(); continue }
        if ($t.StartsWith(';') -or $t.StartsWith('#')) { $block += $t.Substring(1).Trim(); continue }
        if ($t -notmatch '^([A-Za-z0-9_]+)\s*=(.*)$') { continue }
        $key = $Matches[1]; $raw = $Matches[2]
        if ($RenamedKeys.ContainsKey($key)) { $key = $RenamedKeys[$key] }
        $values[$key] = (Split-IniValue $raw).Value        # the last line of a key counts, as in Larp
        $comments = $block; $block = @()
        if ($list | Where-Object { $_.Key -eq $key }) { continue }
        # The values run from the "Values:" line to the end of the block (a long one wraps).
        $vi = -1; for ($i = 0; $i -lt $comments.Count; $i++) { if ($comments[$i] -like 'Values:*') { $vi = $i } }
        $text = (@($(if ($vi -ge 0) { $comments | Select-Object -First $vi } else { $comments })) -join ' ').Trim()
        $label = $key; $desc = $text
        $i = $text.IndexOf('. ')
        if ($i -gt 0) { $label = $text.Substring(0, $i); $desc = $text.Substring($i + 2).Trim() }
        elseif ($text) { $label = $text.TrimEnd('.'); $desc = '' }
        if ($LabelFix.ContainsKey($key)) { $label = $LabelFix[$key]; $desc = $text }
        $kind = 'combo'; $items = @('default'); $restart = $false
        if ($vi -ge 0) {
            $v = ($comments[$vi..($comments.Count - 1)] -join ' ').Substring(7).Trim()
            $restart = $v -match 'next start'
            $v = ([regex]::Split($v, '\.\s+(?=[A-Z])', 2))[0].TrimEnd('.')
            $items = @()
            foreach ($it in ($v -split ',')) {
                $range = [regex]::Match($it, '\((-?\d+) to (-?\d+)\)')
                $it = ($it -replace '\s*\(.*?\)', '').Trim()
                if (-not $it) { continue }
                if ($it -match '^(-?\d+) to (-?\d+)$') { $items += ([int]$Matches[1]..[int]$Matches[2] | ForEach-Object { "$_" }) }
                elseif ($it -match 'path') { $kind = 'text' }
                elseif ($it -match 'number' -and $range.Success) { $items += ([int]$range.Groups[1].Value..[int]$range.Groups[2].Value | ForEach-Object { "$_" }) }
                elseif ($it -notmatch '\s(a|or)\s') { $items += $it }
            }
        }
        if ($key -eq 'frame_rate') { continue }   # options.ini's frame_rate (LARP_FRAME_RATE) wins over it
        $s = New-Setting 'settings' $key $label $desc $items 'default' -Untested:($section -eq 'untested') -Restart:$restart $null $kind
        $s.Section = $section; $s.Block = @($comments)
        [void]$list.Add($s)
    }
    @{ List = $list; Values = $values }
}

# key = value from an ini; commented-out "; key = value" lines count when $commented.
function Read-IniValues($path, [switch]$Commented) {
    $h = @{}
    if (-not (Test-Path $path)) { return $h }
    foreach ($l in [IO.File]::ReadAllLines($path)) {
        if ($l -match '^\s*([A-Za-z0-9_]+)\s*=\s*([^;#]*)') { $h[$Matches[1]] = $Matches[2].Trim() }
        elseif ($Commented -and $l -match '^\s*;\s*([A-Za-z0-9_]+)\s*=\s*([^;#]*)') { if (-not $h.ContainsKey($Matches[1])) { $h[$Matches[1]] = $Matches[2].Trim() } }
    }
    $h
}

# Writes $changes (key -> value; $null takes the key out) into $path, keeping every other line; a commented
# "; key =" line is taken over when $Commented, else the key is added at the end.
function Write-IniValues($path, $changes, [switch]$Commented) {
    $lines = New-Object System.Collections.Generic.List[string]
    if (Test-Path $path) { $lines.AddRange([string[]][IO.File]::ReadAllLines($path)) }
    foreach ($k in @($changes.Keys)) {
        $re = '^\s*' + [regex]::Escape($k) + '\s*='
        if ($null -eq $changes[$k]) {
            for ($i = $lines.Count - 1; $i -ge 0; $i--) { if ($lines[$i] -match $re) { $lines.RemoveAt($i) } }
            continue
        }
        $idx = -1
        for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match $re) { $idx = $i; break } }
        if ($idx -lt 0 -and $Commented) {
            $re2 = '^\s*;\s*' + [regex]::Escape($k) + '\s*='
            for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match $re2) { $idx = $i; break } }
        }
        if ($idx -ge 0) { $lines[$idx] = "$k = $($changes[$k])" } else { $lines.Add("$k = $($changes[$k])") }
    }
    New-Item -ItemType Directory -Force (Split-Path -Parent $path) | Out-Null
    [IO.File]::WriteAllLines($path, $lines, (New-Object Text.UTF8Encoding $false))
}

# Writes settings.ini as Larp's menu does (settings/file.rs File::set): a key's last line (or its old name's)
# is replaced, keeping its inline comment; a key the file lacks goes, with the template's comment above it,
# after the last entry of its section, a section the file lacks at the end.
function Write-SettingsIni($path, $changes, $schema) {
    $lines = New-Object System.Collections.Generic.List[string]
    if (Test-Path $path) { $lines.AddRange([string[]][IO.File]::ReadAllLines($path)) }
    foreach ($k in @($changes.Keys)) {
        $names = @($k) + @($RenamedKeys.Keys | Where-Object { $RenamedKeys[$_] -eq $k })
        $idx = -1
        for ($i = 0; $i -lt $lines.Count; $i++) {
            $t = $lines[$i].Trim()
            if ($t -match '^([A-Za-z0-9_]+)\s*=' -and $names -contains $Matches[1]) { $idx = $i }
        }
        $line = "$k = $(Format-IniValue $changes[$k])"
        if ($idx -ge 0) {
            $c = (Split-IniValue ($lines[$idx].Substring($lines[$idx].IndexOf('=') + 1))).Comment
            $lines[$idx] = if ($c) { "$line $c" } else { $line }
            continue
        }
        $s = $schema | Where-Object { $_.Key -eq $k } | Select-Object -First 1
        $sec = if ($s -and $s.Section) { $s.Section } else { 'picture' }
        $add = @(''); if ($s) { $add += @($s.Block | ForEach-Object { "; $_" }) }; $add += $line
        $start = -1; for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i].Trim() -eq "[$sec]") { $start = $i; break } }
        if ($start -lt 0) { $lines.Add(''); $lines.Add("[$sec]"); $lines.AddRange([string[]]@($add | Select-Object -Skip 1)); continue }
        $end = $lines.Count
        for ($i = $start + 1; $i -lt $lines.Count; $i++) { if ($lines[$i].Trim().StartsWith('[')) { $end = $i; break } }
        $after = $start
        for ($i = $end - 1; $i -gt $start; $i--) { if ($lines[$i].Trim() -match '^[A-Za-z0-9_]+\s*=') { $after = $i; break } }
        $lines.InsertRange($after + 1, [string[]]$add)
    }
    New-Item -ItemType Directory -Force (Split-Path -Parent $path) | Out-Null
    [IO.File]::WriteAllLines($path, $lines, (New-Object Text.UTF8Encoding $false))
}

# Launch options Talon kept in TalonLauncher.ini before they moved to menu_style.ini go there once.
function Move-OldOptions {
    $moves = @{ opt_ds_triggers = 'ds_triggers'; opt_mfg_unlocker = 'mfg_unlocker'; opt_card_budget = 'card_budget' }
    $set = @{}
    foreach ($o in @($moves.Keys)) {
        if (-not $cfg.ContainsKey($o)) { continue }
        $v = $cfg[$o]; $cfg.Remove($o)
        $v = switch ($v) { 'on' { '1' } 'off' { '0' } default { $v } }
        if ($o -eq 'opt_ds_triggers' -and $v -eq '1') { continue }          # launch.ps1's own value
        if ($o -eq 'opt_mfg_unlocker' -and $v -eq '0') { continue }
        if ($o -eq 'opt_card_budget' -and $v -notmatch '^\d+$') { continue }
        $set[$moves[$o]] = $v
    }
    if ($set.Count) { Write-IniValues (Join-Path (Get-TitleDataDir) 'menu_style.ini') $set }
    Save-Config
}

function Import-AllSettings {
    $all = New-Object System.Collections.ArrayList
    $vals = @{}
    if (@($cfg.Keys) | Where-Object { $_ -in 'opt_ds_triggers', 'opt_mfg_unlocker', 'opt_card_budget' }) { Move-OldOptions }
    # settings.ini: the template's options the installed Larp knows, then the file's own on top.
    $tpl = Join-Path $root 'settings.template.ini'
    $file = Join-Path (Get-TitleDataDir) 'settings.ini'
    $t = if (Test-Path $tpl) { Read-SettingsIni $tpl } else { @{ List = @(); Values = @{} } }
    $f = if (Test-Path $file) { Read-SettingsIni $file } else { @{ List = @(); Values = @{} } }
    $fromFile = @{}; foreach ($s in $f.List) { $fromFile[$s.Key] = $s }
    $inTemplate = @{}
    foreach ($s in $t.List) {
        $inTemplate[$s.Key] = $true
        if ($fromFile.ContainsKey($s.Key)) { $s = $fromFile[$s.Key] }
        elseif (-not (Test-LarpKnows $(if ($s.Section -eq 'layer') { @($s.Key) } else { @($s.Key, $s.Label) }))) { continue }
        [void]$all.Add($s)
        $vals[$s.Id] = if ($f.Values.ContainsKey($s.Key)) { $f.Values[$s.Key] } else { 'default' }
    }
    foreach ($s in $f.List) {
        if ($inTemplate.ContainsKey($s.Key)) { continue }
        [void]$all.Add($s); $vals[$s.Id] = $f.Values[$s.Key]
    }
    $known = @($all | ForEach-Object { $_.Key })
    # Launcher-side settings.
    $opt = Read-IniValues (Join-Path $larp 'options.ini')
    [void]$all.Add((New-Setting 'options' 'frame_rate' 'Frame-rate cap' 'Frames a second the game aims for. The game''s own is 30. Wins over the cap in the F10 menu.' @('30', '40', '60') '60' -cat 'Display & HUD'))
    $vals['options|frame_rate'] = if ($opt['frame_rate']) { $opt['frame_rate'] } else { '60' }
    [void]$all.Add((New-Setting 'options' 'stream_budget' 'Stream budget (MB)' 'Memory for streamed textures and geometry instead of the console''s: lower it for a card with less memory. At default Larp takes a third of the card''s memory; under about 2500 the game can stop with "TileHeap full". Wins over the F10 menu''s.' @('default', '2000', '3000', '4000', '5000', '6000') 'default' -cat 'System & Launcher' -Restart))
    $vals['options|stream_budget'] = if ($opt['stream_budget']) { $opt['stream_budget'] } else { 'default' }
    $menu = Read-IniValues (Join-Path (Get-TitleDataDir) 'menu_style.ini')
    foreach ($m in $MenuSchema) {
        if (-not (Test-LarpKnows @($m.K))) { continue }
        $def = if ($m.Def) { $m.Def } else { $m.V[0] }
        $disp = if ($m.Disp -is [hashtable]) { $m.Disp }
                elseif ($m.Disp -eq 'pct') { $h = @{}; foreach ($v in $m.V) { $h[$v] = "$v%" }; $h }
                elseif ($m.Disp -eq 'db') { $h = @{}; foreach ($v in $m.V) { $h[$v] = $(if ($v -eq '0') { '0 dB' } else { "+$v dB" }) }; $h }
                elseif ((@($m.V) | Sort-Object) -join ',' -eq '0,1') { $OnOff } else { $null }
        [void]$all.Add((New-Setting 'menu' $m.K $m.L $m.D $m.V $def $null $disp -cat $m.Cat -Restart:([bool]$m.Restart)))
        $vals["menu|$($m.K)"] = if ($menu[$m.K]) { $menu[$m.K] } else { $def }
    }
    foreach ($o in $TalonSchema) {
        if ($o.Unless -and $known -contains $o.Unless) { continue }   # Larp has it as a settings.ini option
        [void]$all.Add((New-Setting 'talon' $o.K $o.L $o.D $o.V $o.Def -cat 'System & Launcher' -Restart))
        $vals["talon|$($o.K)"] = if ($cfg["opt_$($o.K)"]) { $cfg["opt_$($o.K)"] } else { $o.Def }
    }
    $ctlFile = Join-Path $larp 'controls.ini'
    $ctl = if (Test-Path $ctlFile) { Read-IniValues $ctlFile -Commented } else { Read-IniValues (Join-Path $larp 'controls.example.ini') -Commented }
    $newInput = Test-LarpKnows @('wheel_radial_panels')   # the builds that also take vehicle_auto_center = auto
    foreach ($c in $ControlsSchema) {
        if ($c.Needs -and -not (Test-LarpKnows @($c.Needs))) { continue }
        $v = @($c.V); if ($c.Auto -and $newInput) { $v += 'auto' }
        $disp = if ((@($v) | Sort-Object) -join ',' -eq '0,1') { $OnOff } elseif ($c.Auto) { @{ '0' = 'Off'; '1' = 'On'; auto = 'Auto' } } else { $null }
        [void]$all.Add((New-Setting 'controls' $c.K $c.L $c.D $v $c.Def $null $disp -cat 'Controls'))
        $vals["controls|$($c.K)"] = if ($ctl[$c.K]) { $ctl[$c.K] } else { $c.Def }
    }
    $script:allSettings = $all
    $script:savedVals = $vals
    $script:editVals = $vals.Clone()
}

function Get-PresetValues($name) {
    $idx = [array]::IndexOf($PresetNames, $name) - 1   # -1 = Default
    $out = @{}
    foreach ($s in $script:allSettings) {
        if ($s.File -ne 'settings') { continue }
        $isLevel = -not (Compare-Object $Levels $s.Values | Where-Object SideIndicator -eq '<=')
        if ($PresetMap.ContainsKey($s.Key)) { $v = if ($idx -lt 0) { 'default' } else { $PresetMap[$s.Key][$idx] } }
        elseif ($isLevel) { $v = if ($idx -lt 0) { 'default' } else { $Levels[$idx] } }
        else { continue }
        if ($s.Values -contains $v) { $out[$s.Id] = $v }
    }
    $out
}

function Update-PresetState {
    $match = $null
    foreach ($p in $PresetNames) {
        $pv = Get-PresetValues $p
        if ($pv.Count -and -not ($pv.Keys | Where-Object { $script:editVals[$_] -ne $pv[$_] })) { $match = $p; break }
    }
    foreach ($p in $PresetNames) { $ui["Preset$p"].IsChecked = ($p -eq $match) }
    $ui.PresetState.Text = if ($match) { $match.ToUpper() } else { 'CUSTOM' }
    $ui.PresetState.Foreground = Get-Brush $(if ($match) { '#FF2BD47A' } else { '#FFE5232A' })
}

function Update-Dirty {
    $n = @($script:editVals.Keys | Where-Object { $script:editVals[$_] -ne $script:savedVals[$_] }).Count
    $ui.DirtyText.Text = if ($n -eq 1) { '1 unsaved change' } elseif ($n) { "$n unsaved changes" } else { '' }
    $ui.SettingsSave.IsEnabled = $n -gt 0
    $n
}

$script:rowLabels = @{}
$script:building = $false
$onComboChanged = {
    param($s, $e)
    if ($script:building -or -not $s.SelectedItem) { return }
    Set-EditValue $s.Tag $s.SelectedItem.Tag
}
$onTextChanged = {
    param($s, $e)
    if ($script:building) { return }
    Set-EditValue $s.Tag $s.Text.Trim()
}
function Set-EditValue($id, $v) {
    $script:editVals[$id] = $v
    $lbl = $script:rowLabels[$id]
    if ($lbl) { $lbl.Foreground = Get-Brush $(if ($v -ne $script:savedVals[$id]) { '#FFF2A33F' } else { 'White' }) }
    Update-PresetState
    [void](Update-Dirty)
}

function New-Badge($text, $color) {
    $b = New-Object Windows.Controls.Border -Property @{ CornerRadius = 4; Padding = '5,1'; Margin = '8,0,0,0'; VerticalAlignment = 'Center'; Background = (Get-Brush $color) }
    $b.Child = New-Object Windows.Controls.TextBlock -Property @{ Text = $text; FontSize = 9; FontFamily = 'Bahnschrift SemiBold'; Foreground = (Get-Brush '#E6FFFFFF') }
    $b
}

function New-Row($s) {
    $g = New-Object Windows.Controls.Grid -Property @{ Margin = '0,11,0,11' }
    $g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
    $g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = 200 }))
    $left = New-Object Windows.Controls.StackPanel -Property @{ Margin = '0,0,18,0' }
    $head = New-Object Windows.Controls.StackPanel -Property @{ Orientation = 'Horizontal' }
    $cur = $script:editVals[$s.Id]
    $lbl = New-Object Windows.Controls.TextBlock -Property @{ Text = $s.Label; FontSize = 13.5; FontFamily = 'Bahnschrift SemiBold, Segoe UI'
        Foreground = (Get-Brush $(if ($cur -ne $script:savedVals[$s.Id]) { '#FFF2A33F' } else { 'White' })) }
    $script:rowLabels[$s.Id] = $lbl
    [void]$head.Children.Add($lbl)
    if ($s.Restart) { [void]$head.Children.Add((New-Badge 'NEXT START' '#99A3121A')) }
    if ($s.Untested) { [void]$head.Children.Add((New-Badge 'UNTESTED' '#55FF8A1F')) }
    [void]$left.Children.Add($head)
    if ($s.Desc) {
        [void]$left.Children.Add((New-Object Windows.Controls.TextBlock -Property @{ Text = $s.Desc; FontSize = 11.5; TextWrapping = 'Wrap'; Foreground = (Get-Brush '#88FFFFFF'); Margin = '0,3,0,0' }))
    }
    [void]$g.Children.Add($left)

    if ($s.Kind -eq 'text') {
        $c = New-Object Windows.Controls.TextBox -Property @{ Style = $win.FindResource('DarkText'); Tag = $s.Id; Text = $cur; VerticalAlignment = 'Center'; ToolTip = 'default, or a folder path' }
        $c.Add_TextChanged($onTextChanged)
    } else {
        $c = New-Object Windows.Controls.ComboBox -Property @{ Style = $win.FindResource('DarkCombo'); Tag = $s.Id; VerticalAlignment = 'Center' }
        $vals = @($s.Values); if ($cur -and $vals -notcontains $cur) { $vals += $cur }
        foreach ($v in $vals) {
            $text = if ($s.Display -and $s.Display.ContainsKey($v)) { $s.Display[$v] } else { Format-Value $v }
            if ($v -eq $s.Default -and $v -ne 'default') { $text += '  (default)' }
            $item = New-Object Windows.Controls.ComboBoxItem -Property @{ Content = $text; Tag = $v }
            [void]$c.Items.Add($item)
            if ($v -eq $cur) { $c.SelectedItem = $item }
        }
        $c.Add_SelectionChanged($onComboChanged)
    }
    [Windows.Controls.Grid]::SetColumn($c, 1)
    [void]$g.Children.Add($c)
    $wrap = New-Object Windows.Controls.Border -Property @{ BorderThickness = '0,0,0,1'; BorderBrush = (Get-Brush '#14FFFFFF') }
    $wrap.Child = $g
    $wrap
}

function Show-Rows($list, [switch]$Grouped) {
    $script:building = $true
    $ui.RowsPanel.Children.Clear()
    $script:rowLabels = @{}
    $lastCat = $null
    foreach ($s in $list) {
        if ($Grouped -and $s.Category -ne $lastCat) {
            [void]$ui.RowsPanel.Children.Add((New-Object Windows.Controls.TextBlock -Property @{ Text = $s.Category.ToUpper(); FontFamily = 'Bahnschrift SemiBold'; FontSize = 11; Foreground = (Get-Brush '#FFF2A33F'); Margin = '0,16,0,0' }))
            $lastCat = $s.Category
        }
        [void]$ui.RowsPanel.Children.Add((New-Row $s))
    }
    if ($list.Count -eq 0) {
        [void]$ui.RowsPanel.Children.Add((New-Object Windows.Controls.TextBlock -Property @{ Text = 'No settings match.'; Foreground = (Get-Brush '#88FFFFFF'); Margin = '0,20,0,0' }))
    }
    $ui.RowsScroll.ScrollToTop()
    $script:building = $false
}

function Show-Category($cat) {
    $list = @($script:allSettings | Where-Object Category -eq $cat)
    Show-Rows $list
    if ($cat -eq 'Controls') {
        $b = New-Object Windows.Controls.Button -Property @{ Style = $win.FindResource('Ghost'); Content = 'EDIT KEY BINDINGS (controls.ini)'; Height = 34; Margin = '0,16,0,10'; HorizontalAlignment = 'Left' }
        $b.Add_Click({ Open-ControlsIni })
        [void]$ui.RowsPanel.Children.Add($b)
    }
}

function Open-ControlsIni {
    $f = Join-Path $larp 'controls.ini'
    if (-not (Test-Path $f)) { Copy-Item (Join-Path $larp 'controls.example.ini') $f }
    Start-Process notepad.exe $f
}

function Initialize-Nav {
    $ui.NavList.Items.Clear()
    foreach ($c in $Categories) {
        $n = @($script:allSettings | Where-Object Category -eq $c).Count
        if (-not $n) { continue }
        $dp = New-Object Windows.Controls.DockPanel
        $cnt = New-Object Windows.Controls.TextBlock -Property @{ Text = "$n"; FontSize = 11; Opacity = 0.55; VerticalAlignment = 'Center' }
        [Windows.Controls.DockPanel]::SetDock($cnt, 'Right')
        [void]$dp.Children.Add($cnt)
        [void]$dp.Children.Add((New-Object Windows.Controls.TextBlock -Property @{ Text = $c }))
        [void]$ui.NavList.Items.Add((New-Object Windows.Controls.ListBoxItem -Property @{ Content = $dp; Tag = $c }))
    }
}

# The launcher tools at the top are always there; LarpCity's own settings only once it is installed.
function Open-Settings {
    $inst = Test-Installed
    $vis = if ($inst) { 'Visible' } else { 'Collapsed' }
    foreach ($k in 'SettingsBody', 'PresetPanel', 'SettingsSave', 'SettingsNote') { $ui[$k].Visibility = $vis }
    $ui.SettingsEmpty.Visibility = if ($inst) { 'Collapsed' } else { 'Visible' }
    $ui.ToolsStatus.Text = ''
    if ($inst) {
        Import-AllSettings
        Initialize-Nav
        $ui.SettingsSub.Text = "Launcher tools and $($script:allSettings.Count) LarpCity options in one place"
        $ui.SearchBox.Text = ''
        $ui.NavList.SelectedIndex = 0
        Update-PresetState
    } else {
        $script:editVals = @{}; $script:savedVals = @{}
        $ui.SettingsSub.Text = 'Launcher tools: LarpCity options appear once it is installed'
    }
    [void](Update-Dirty)
    $ui.SettingsPage.Visibility = 'Visible'
    $ui.MainPanel.Visibility = 'Hidden'; $ui.Logo.Visibility = 'Hidden'
}

function Close-Settings {
    if ((Update-Dirty) -gt 0 -and (Show-Message 'Discard your unsaved changes?' 'YesNo' 'Question') -ne 'Yes') { return }
    $ui.SettingsPage.Visibility = 'Collapsed'
    $ui.MainPanel.Visibility = 'Visible'; $ui.Logo.Visibility = 'Visible'
    Update-View
}

# A settings.ini as Larp writes one: the template, less the options the installed Larp does not know.
function New-SettingsFile($target, $schema) {
    $keep = @{ frame_rate = $true }; foreach ($s in $schema) { $keep[$s.Key] = $true }   # frame_rate: not on the page
    $groups = New-Object System.Collections.ArrayList; $cur = @()
    foreach ($l in [IO.File]::ReadAllLines((Join-Path $root 'settings.template.ini'))) {
        if ($l.Trim()) { $cur += $l } else { [void]$groups.Add($cur); $cur = @() }
    }
    [void]$groups.Add($cur)
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($g in $groups) {
        if ($g.Count -and $g[-1] -match '^([a-z0-9_]+)\s*=' -and -not $keep[$Matches[1]]) { continue }
        if ($out.Count) { $out.Add('') }
        $out.AddRange([string[]]$g)
    }
    New-Item -ItemType Directory -Force (Split-Path -Parent $target) | Out-Null
    [IO.File]::WriteAllLines($target, $out, (New-Object Text.UTF8Encoding $false))
}

function Save-Settings {
    if ($script:game) { Show-Message 'Close the game first: it rewrites its settings from the F10 menu.' 'OK' 'Warning' | Out-Null; return }
    $changed = @{}
    foreach ($id in $script:editVals.Keys) {
        if ($script:editVals[$id] -eq $script:savedVals[$id]) { continue }
        $file, $key = $id -split '\|', 2
        if (-not $changed[$file]) { $changed[$file] = @{} }
        $changed[$file][$key] = $script:editVals[$id]
    }
    try {
        $data = Get-TitleDataDir
        if ($changed['settings']) {
            $target = Join-Path $data 'settings.ini'
            $schema = @($script:allSettings | Where-Object File -eq 'settings')
            if (-not (Test-Path $target)) { New-SettingsFile $target $schema }
            Write-SettingsIni $target $changed['settings'] $schema
        }
        if ($changed['menu']) {
            # A start option set to its first value leaves the file, as Larp's menu does.
            $m = @{}
            foreach ($k in $changed['menu'].Keys) {
                $s = $script:allSettings | Where-Object Id -eq "menu|$k" | Select-Object -First 1
                $v = $changed['menu'][$k]
                $m[$k] = if ($v -eq 'default' -or ($s -and $v -eq $s.Default)) { $null } else { $v }
            }
            Write-IniValues (Join-Path $data 'menu_style.ini') $m
        }
        if ($changed['options']) { Write-IniValues (Join-Path $larp 'options.ini') $changed['options'] }
        if ($changed['controls']) {
            $f = Join-Path $larp 'controls.ini'
            if (-not (Test-Path $f)) { Copy-Item (Join-Path $larp 'controls.example.ini') $f }
            Write-IniValues $f $changed['controls'] -Commented
        }
        if ($changed['talon']) { foreach ($k in $changed['talon'].Keys) { $cfg["opt_$k"] = $changed['talon'][$k] }; Save-Config }
    } catch { Show-Message "Saving failed:`n$($_.Exception.Message)" 'OK' 'Error' | Out-Null; return }
    $script:savedVals = $script:editVals.Clone()
    foreach ($id in $script:rowLabels.Keys) { $script:rowLabels[$id].Foreground = Get-Brush 'White' }
    [void](Update-Dirty)
    $ui.DirtyText.Text = 'Saved.'
}

function Invoke-Preset($name) {
    $pv = Get-PresetValues $name
    foreach ($k in $pv.Keys) { $script:editVals[$k] = $pv[$k] }
    $sel = $ui.NavList.SelectedItem
    if ($ui.SearchBox.Text.Trim()) { Invoke-Search } elseif ($sel) { Show-Category $sel.Tag }
    Update-PresetState
    [void](Update-Dirty)
}

function Invoke-Search {
    $q = $ui.SearchBox.Text.Trim()
    $ui.SearchHint.Visibility = if ($ui.SearchBox.Text) { 'Collapsed' } else { 'Visible' }
    if (-not $q) { if ($ui.NavList.SelectedIndex -lt 0) { $ui.NavList.SelectedIndex = 0 }; return }
    $script:searching = $true
    $ui.NavList.SelectedIndex = -1
    $script:searching = $false
    $hits = @($script:allSettings | Where-Object { $_.Label -like "*$q*" -or $_.Key -like "*$q*" -or $_.Desc -like "*$q*" } |
        Sort-Object { [array]::IndexOf($Categories, $_.Category) })
    Show-Rows $hits -Grouped
}

# The console: the F10 menu keeps it in menu_style.ini and `larp run` takes it from there when the command
# line names none (launch.ps1 passes --console only for Series S), so the two are kept the same.
function Get-MenuConsole {
    $c = (Read-IniValues (Join-Path (Get-TitleDataDir) 'menu_style.ini'))['console']
    if ($c -in 'series-x', 'series-s') { if ($cfg['console'] -ne $c) { $cfg['console'] = $c; Save-Config }; return $c }
    $cfg['console']
}
function Set-Console($c) {
    if (-not $script:consoleReady) { return }
    $cfg['console'] = $c; Save-Config
    if (Test-Installed) { try { Write-IniValues (Join-Path (Get-TitleDataDir) 'menu_style.ini') @{ console = $c } } catch { } }
}

# Launch switches from the System page go into a copy of launch.ps1 (bin\talon-launch.ps1, made anew at each
# start, so a Larp update's launch.ps1 is always the base). Without the expected lines, launch.ps1 runs as is.
# Put into talon-launch.ps1 before it waits for the game. That script runs as long as the game does, so the icon
# it loads stays valid after the launcher closes, and it can keep the window's name.
# - Icon: WM_SETICON is posted (never sent) so a busy game cannot stall it, a few times over the first seconds in
#   case the game sets its own icon after opening its window, and again for any new window (fullscreen can make one).
# - Name: the game sets its title ("Americas LarpCity v1.3.0") again and again, so a fix once a second flickers.
#   A WinEvent hook on the game's process reports each title change as it happens, and the title is put back to
#   "TalonLauncher | LarpCity v1.3.0" at once. Reading a title sends the game nothing; the fix is a timed send
#   (at most 500 ms) so a busy game cannot stall this script either.
$GameIconCode = @'
# --- TalonLauncher: the game window gets TalonLauncher's icon and name ---
try {
    Add-Type -TypeDefinition @"
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;

public static class TalonWindow {
    delegate void WinEventProc(IntPtr hook, uint ev, IntPtr hwnd, int idObject, int idChild, uint thread, uint time);
    [StructLayout(LayoutKind.Sequential)] struct MSG { public IntPtr hwnd; public uint message; public IntPtr wParam, lParam; public uint time; public int x, y, priv; }
    [DllImport("user32.dll")] static extern IntPtr SetWinEventHook(uint min, uint max, IntPtr mod, WinEventProc proc, uint pid, uint tid, uint flags);
    [DllImport("user32.dll")] static extern bool UnhookWinEvent(IntPtr hook);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr LoadImage(IntPtr hinst, string name, uint type, int cx, int cy, uint load);
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr hwnd, uint msg, IntPtr wp, IntPtr lp);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr hwnd, StringBuilder s, int max);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr SendMessageTimeout(IntPtr hwnd, uint msg, IntPtr wp, string lp, uint flags, uint ms, out IntPtr result);
    [DllImport("user32.dll")] static extern uint MsgWaitForMultipleObjects(uint n, IntPtr[] handles, bool all, uint ms, uint wake);
    [DllImport("user32.dll")] static extern bool PeekMessage(out MSG m, IntPtr hwnd, uint min, uint max, uint remove);
    [DllImport("user32.dll")] static extern bool TranslateMessage(ref MSG m);
    [DllImport("user32.dll")] static extern IntPtr DispatchMessage(ref MSG m);

    const string Prefix = "TalonLauncher | ";
    static readonly Regex Name = new Regex("^(.*?)(LarpCity.*)$");
    static WinEventProc onEvent;   // kept, so the collector never frees the callback
    static bool fixing;

    // "Americas LarpCity v1.3.0" -> "TalonLauncher | LarpCity v1.3.0"; other titles are left alone.
    static void FixName(IntPtr hwnd) {
        if (fixing || hwnd == IntPtr.Zero) return;
        var sb = new StringBuilder(512);
        GetWindowText(hwnd, sb, 512);
        string now = sb.ToString();
        Match m = Name.Match(now);
        if (!m.Success) return;
        string want = Prefix + m.Groups[2].Value;
        if (now == want) return;
        fixing = true;
        IntPtr r;
        SendMessageTimeout(hwnd, 0x000C, IntPtr.Zero, want, 0x0002, 500, out r);   // WM_SETTEXT, SMTO_ABORTIFHUNG
        fixing = false;
    }

    // Runs until the game ends.
    public static void Run(Process p, string ico) {
        IntPtr big = LoadImage(IntPtr.Zero, ico, 1, 48, 48, 0x10);
        IntPtr small = LoadImage(IntPtr.Zero, ico, 1, 32, 32, 0x10);
        onEvent = (evHook, ev, evHwnd, idObject, idChild, evThread, evTime) => { if (idObject == 0 && idChild == 0) FixName(evHwnd); };
        // EVENT_OBJECT_NAMECHANGE from the game's process only; WINEVENT_OUTOFCONTEXT | WINEVENT_SKIPOWNPROCESS
        IntPtr hook = SetWinEventHook(0x800C, 0x800C, IntPtr.Zero, onEvent, (uint)p.Id, 0, 0x0002);
        IntPtr[] waitOn = { p.Handle };
        IntPtr seen = IntPtr.Zero;
        int iconSent = 0;
        int next = Environment.TickCount;
        try {
            while (true) {
                int left = next - Environment.TickCount;
                uint w = MsgWaitForMultipleObjects(1, waitOn, false, (uint)Math.Max(left, 0), 0x04FF);   // QS_ALLINPUT
                if (w == 0 || w == 0xFFFFFFFF) break;   // the game ended (or the wait failed)
                MSG msg;
                while (PeekMessage(out msg, IntPtr.Zero, 0, 0, 1)) { TranslateMessage(ref msg); DispatchMessage(ref msg); }
                if (Environment.TickCount - next < 0) continue;
                next = Environment.TickCount + 1000;
                // Once a second: the game's window, its icon, and its name (in case an event was missed).
                p.Refresh();
                IntPtr h = p.MainWindowHandle;
                if (h == IntPtr.Zero) continue;
                if (h != seen) { seen = h; iconSent = 0; }
                if (iconSent < 5 && big != IntPtr.Zero) {
                    PostMessage(h, 0x0080, (IntPtr)1, big);     // WM_SETICON, ICON_BIG
                    PostMessage(h, 0x0080, IntPtr.Zero, small);
                    iconSent++;
                }
                FixName(h);
            }
        } finally { if (hook != IntPtr.Zero) UnhookWinEvent(hook); }
    }
}
"@
    [TalonWindow]::Run($p, '__ICO__')
} catch {}
'@

function New-LaunchScript {
    $src = Join-Path $larp 'bin\launch.ps1'
    $text = [IO.File]::ReadAllText($src)
    $anchor = "`$logs = Join-Path `$here 'logs'"
    if ($text.IndexOf($anchor) -lt 0) { return $src }
    $ins = "# --- TalonLauncher settings ---`r`n"
    $file = Join-Path (Get-TitleDataDir) 'settings.ini'
    $hasHdr = (Test-Path $file) -and (Read-IniValues $file).ContainsKey('hdr') -or (Test-LarpKnows @('hdr', 'HDR10 output'))
    foreach ($t in $TalonSchema | Where-Object Env) {
        if ($t.Unless -eq 'hdr' -and $hasHdr) { continue }   # settings.ini's hdr, which LARP_HDR would fix
        $v = if ($cfg["opt_$($t.K)"]) { $cfg["opt_$($t.K)"] } else { $t.Def }
        $ins += if ($v -eq 'on') { "`$env:$($t.Env) = '1'`r`n" } else { "Remove-Item env:$($t.Env) -ErrorAction SilentlyContinue`r`n" }
    }
    # The variables launch.ps1 sets for options the F10 menu keeps in menu_style.ini: cleared, so the menu's
    # (and this page's) choice counts and F10 can still change it.
    foreach ($m in $MenuSchema | Where-Object Env) {
        if (Test-LarpKnows @($m.K)) { $ins += "Remove-Item env:$($m.Env) -ErrorAction SilentlyContinue`r`n" }
    }
    $text = $text.Replace($anchor, $ins + $anchor)
    # The game window wears TalonLauncher's icon: only in this copy, so series-x.cmd and series-s.cmd keep Larp's.
    $wait = '$p.WaitForExit()'
    $at = $text.IndexOf($wait)
    if ($at -ge 0 -and (Test-Path $icoFile)) {
        $text = $text.Substring(0, $at) + $GameIconCode.Replace('__ICO__', $icoFile.Replace("'", "''")) + "`r`n" + $text.Substring($at)
    }
    $dst = Join-Path $larp 'bin\talon-launch.ps1'
    [IO.File]::WriteAllText($dst, $text, (New-Object Text.UTF8Encoding $true))
    $dst
}

# =========================================================================================== profiles
# A save profile is a saves folder. The active profile's is the live one, Larp\data\<title>\saves, which the game
# (and series-x.cmd) use as always; the others wait in Larp\profiles\<name>\saves. Switching moves the two folders
# (a rename on the same drive: instant, whatever their size). Larp\profiles\active.txt names the active profile,
# and every profile has a folder in Larp\profiles, so a new profile is listed before it has saves.
$profRoot = Join-Path $larp 'profiles'
$profActiveFile = Join-Path $profRoot 'active.txt'
$script:profileReady = $false

function Get-ActiveProfile {
    if (Test-Path $profActiveFile) { $n = "$(Get-Content $profActiveFile -TotalCount 1)".Trim(); if ($n) { return $n } }
    'Default'
}
function Get-Profiles {
    New-Item -ItemType Directory -Force (Join-Path $profRoot (Get-ActiveProfile)) | Out-Null
    @(Get-ChildItem -LiteralPath $profRoot -Directory | ForEach-Object Name | Sort-Object)
}
function Get-LiveSaves { Join-Path (Get-TitleDataDir) 'saves' }

# Why $n cannot name a new profile, or $null if it can.
function Test-ProfileName($n) {
    if (-not $n) { return 'Type a name for the new profile.' }
    if ($n.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0 -or $n -match '^\.|\.$') { return "A profile name cannot contain \ / : * ? `" < > | or start or end with a dot." }
    if ($n -match '^(CON|PRN|AUX|NUL|COM\d|LPT\d)$') { return "$n is a name Windows keeps for itself. Pick another." }
    if (Get-Profiles | Where-Object { $_ -eq $n }) { return "There is already a profile called $n." }
    $null
}

# Makes $name the active profile: parks the live saves in the current profile's folder and moves $name's in.
function Switch-Profile($name) {
    $cur = Get-ActiveProfile
    if ($name -eq $cur) { return }
    $live = Get-LiveSaves
    $park = Join-Path $profRoot "$cur\saves"
    $next = Join-Path $profRoot "$name\saves"
    New-Item -ItemType Directory -Force (Split-Path $live), (Join-Path $profRoot $cur), (Join-Path $profRoot $name) | Out-Null
    if (Test-Path -LiteralPath $park) { throw "The profile $cur already has a saves folder waiting in:`n$park`n`nMove it somewhere else first, so nothing is overwritten." }
    if (Test-Path -LiteralPath $live) { Move-Item -LiteralPath $live $park }
    try { if (Test-Path -LiteralPath $next) { Move-Item -LiteralPath $next $live } }
    catch { if (Test-Path -LiteralPath $park) { Move-Item -LiteralPath $park $live }; throw }
    $name | Set-Content -Encoding utf8 $profActiveFile
}

function Update-Profiles {
    $script:profileReady = $false
    $ui.ProfileCombo.Items.Clear()
    foreach ($p in Get-Profiles) { [void]$ui.ProfileCombo.Items.Add($p) }
    $ui.ProfileCombo.SelectedItem = Get-ActiveProfile
    $ui.ProfileDelBtn.IsEnabled = $ui.ProfileCombo.Items.Count -gt 1
    $script:profileReady = $true
}

function Set-ProfileEdit($on) {
    $script:profileEditing = $on
    $ui.ProfileNameBox.Visibility = if ($on) { 'Visible' } else { 'Collapsed' }
    $ui.ProfileCombo.Visibility = if ($on) { 'Collapsed' } else { 'Visible' }
    $ui.ProfileNewBtn.Content = if ($on) { 'CREATE' } else { 'NEW' }
    $ui.ProfileDelBtn.Content = if ($on) { 'CANCEL' } else { 'DELETE' }
    if ($on) { $ui.ProfileDelBtn.IsEnabled = $true; $ui.ProfileNameBox.Text = ''; [void]$ui.ProfileNameBox.Focus() }
    else { Update-Profiles }
}

function Test-ProfileBusy {
    if ($script:game) { Show-Message 'Close the game first: it is using the saves of the current profile.' 'OK' 'Warning' | Out-Null; return $true }
    $false
}

function Invoke-ProfilePicked {
    if (-not $script:profileReady) { return }
    $n = [string]$ui.ProfileCombo.SelectedItem
    if (-not $n -or $n -eq (Get-ActiveProfile)) { return }
    if (Test-ProfileBusy) { Update-Profiles; return }
    try { Switch-Profile $n; Set-Status "Profile $n is active: PLAY uses its saves." }
    catch { Show-Message "Could not switch to the profile ${n}:`n$($_.Exception.Message)" 'OK' 'Warning' | Out-Null }
    Update-Profiles
}

function New-Profile {
    $n = $ui.ProfileNameBox.Text.Trim()
    $err = Test-ProfileName $n
    if ($err) { Show-Message $err 'OK' 'Warning' | Out-Null; [void]$ui.ProfileNameBox.Focus(); return }
    if (Test-ProfileBusy) { return }
    New-Item -ItemType Directory -Force (Join-Path $profRoot $n) | Out-Null
    Set-ProfileEdit $false
    $ui.ProfileCombo.SelectedItem = $n   # switches to it: a new profile starts with no saves
}

function Remove-Profile {
    $n = [string]$ui.ProfileCombo.SelectedItem
    $others = @(Get-Profiles | Where-Object { $_ -ne $n })
    if (-not $n -or -not $others) { return }
    if (Test-ProfileBusy) { return }
    if ((Show-Message "Delete the profile `"$n`"?`n`nIts saves go to the Recycle Bin, so you can still get them back from there." 'YesNo' 'Warning') -ne 'Yes') { return }
    try {
        Add-Type -AssemblyName Microsoft.VisualBasic
        $act = Get-ActiveProfile
        $live = Get-LiveSaves
        $dirs = @(Join-Path $profRoot $n)
        if ($n -eq $act) { $dirs = @($live) + $dirs }
        foreach ($d in $dirs) {
            if (Test-Path -LiteralPath $d) { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($d, 'OnlyErrorDialogs', 'SendToRecycleBin') }
        }
        if ($n -eq $act) {
            # The live saves are gone: the next profile's come in.
            $to = if ($others -contains 'Default') { 'Default' } else { $others[0] }
            $next = Join-Path $profRoot "$to\saves"
            if (Test-Path -LiteralPath $next) { Move-Item -LiteralPath $next $live }
            $to | Set-Content -Encoding utf8 $profActiveFile
        }
        Set-Status "Profile $n deleted (its saves are in the Recycle Bin)."
    } catch { Show-Message "Could not delete the profile ${n}:`n$($_.Exception.Message)" 'OK' 'Warning' | Out-Null }
    Update-Profiles
}

# ============================================================================================= wiring
$ui.ProfileCombo.Add_SelectionChanged({ Invoke-ProfilePicked })
$ui.ProfileNewBtn.Add_Click({ if ($script:profileEditing) { New-Profile } else { Set-ProfileEdit $true } })
$ui.ProfileDelBtn.Add_Click({ if ($script:profileEditing) { Set-ProfileEdit $false } else { Remove-Profile } })
$ui.ProfileNameBox.Add_KeyDown({
    param($s, $e)
    if ($e.Key -eq 'Return') { New-Profile; $e.Handled = $true }
    elseif ($e.Key -eq 'Escape') { Set-ProfileEdit $false; $e.Handled = $true }
})
$ui.TitleBar.Add_MouseLeftButtonDown({ $win.DragMove() })
$ui.MinBtn.Add_Click({ $win.WindowState = 'Minimized' })
$ui.CloseBtn.Add_Click({ $win.Close() })
$ui.BrowseBtn.Add_Click({ [void](Invoke-Browse) })
$ui.PlayBtn.Add_Click({ Invoke-Play })
$ui.UpdateBtn.Add_Click({ Start-Install $null })
$ui.ImportLink.Add_Click({ Invoke-Import })
$ui.FolderLink.Add_Click({ if (Test-Path $larp) { Start-Process explorer.exe $larp } else { Start-Process explorer.exe $root } })
$ui.GearBtn.Add_Click({ if ($ui.SettingsPage.Visibility -eq 'Visible') { Close-Settings } else { Open-Settings } })
$ui.SettingsBack.Add_Click({ Close-Settings })
$ui.SettingsSave.Add_Click({ Save-Settings })
foreach ($p in $PresetNames) { $ui["Preset$p"].Tag = $p; $ui["Preset$p"].Add_Click({ param($s, $e) Invoke-Preset $s.Tag }) }
$ui.NavList.Add_SelectionChanged({
    $sel = $ui.NavList.SelectedItem
    if (-not $sel -or $script:searching) { return }
    if ($ui.SearchBox.Text) { $script:searching = $true; $ui.SearchBox.Text = ''; $ui.SearchHint.Visibility = 'Visible'; $script:searching = $false }
    Show-Category $sel.Tag
})
$ui.SearchBox.Add_TextChanged({ if (-not $script:searching) { Invoke-Search } })
$ui.LogLink.Add_Click({
    $f = Join-Path $larp 'logs\play.log'
    if (Test-Path $f) { Start-Process notepad.exe $f } else { Show-Message 'No log yet: it is written when the game runs.' }
})
$ui.GitHubLink.Add_Click({ Start-Process "https://github.com/$Repo/releases" })
$ui.LauncherGitHubLink.Add_Click({ Start-Process "https://github.com/$LauncherRepo" })
$ui.ShortcutLink.Add_Click({ Request-Shortcuts -Force })
$ui.RadioX.Add_Checked({ Set-Console 'series-x' })
$ui.RadioS.Add_Checked({ Set-Console 'series-s' })
$ui.IntroCheck.Add_Click({ $cfg['intro'] = if ($ui.IntroCheck.IsChecked) { '1' } else { '0' }; Save-Config })

$script:consoleReady = $false
if ((Get-MenuConsole) -eq 'series-s') { $ui.RadioS.IsChecked = $true } else { $ui.RadioX.IsChecked = $true }
$script:consoleReady = $true
$ui.IntroCheck.IsChecked = $cfg['intro'] -eq '1'

$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(120)
$timer.Add_Tick({
    $j = $script:job
    if ($j) {
        if (-not $j.Quiet) {
            if ($sync.Progress -ge 0) { $ui.Progress.Value = $sync.Progress }
            if ($sync.Status) { $ui.StatusText.Text = $sync.Status }
        }
        if ($j.Handle.IsCompleted) {
            $script:job = $null
            try { [void]$j.PS.EndInvoke($j.Handle) } catch { if (-not $sync.Error) { $sync.Error = $_.Exception.Message } }
            $j.PS.Dispose(); $j.RS.Dispose()
            if (-not $j.Quiet) { Set-Busy $false }
            & $j.OnDone
        }
    }
    # Waiting on the game's window (checked once a second): when it opens, the launcher's job is done.
    if ($script:game -and -not $script:game.HasExited -and $script:gameStarted -and (Get-Date) -ge $script:nextWindowCheck) {
        $script:nextWindowCheck = (Get-Date).AddSeconds(1)
        if (Test-GameWindow) { $script:gameStarted = $null; $timer.Stop(); $win.Close(); return }
    }
    if ($script:game -and $script:game.HasExited) {
        $code = $script:game.ExitCode
        $script:game = $null
        $script:gameStarted = $null
        $ui.PlayBtn.IsEnabled = $true
        # F10 may have switched the console for the next start.
        $script:consoleReady = $false
        if ((Get-MenuConsole) -eq 'series-s') { $ui.RadioS.IsChecked = $true } else { $ui.RadioX.IsChecked = $true }
        $script:consoleReady = $true
        Update-View
        $win.WindowState = 'Normal'; [void]$win.Activate()
        if ($code -ne 0) {
            Set-Status "The game exited with code $code."
            if ((Show-Message "The game exited with code $code.`n`nOpen the log?" 'YesNo' 'Warning') -eq 'Yes') {
                $f = Join-Path $larp 'logs\play.log'; if (Test-Path $f) { Start-Process notepad.exe $f }
            }
        } else { Set-Status 'Game closed. See you next flight.' }
    }
})

$win.Add_Loaded({
    Update-View
    try { Update-Profiles } catch { Set-Status "Save profiles unavailable: $($_.Exception.Message)" }
    $timer.Start()
    Start-Check
})
# First start: offer desktop and Start menu shortcuts once the window is on screen.
if (-not $RenderTo) {
    $win.Add_ContentRendered({
        if ($script:shortcutsDone) { return }
        $script:shortcutsDone = $true
        Update-Shortcuts
        Request-Shortcuts
    })
}
$win.Add_Closing({
    param($s, $e)
    if ($script:job -and -not $script:job.Quiet) {
        if ((Show-Message 'A download or copy is still running. Quit anyway?' 'YesNo' 'Warning') -ne 'Yes') { $e.Cancel = $true }
    }
})

if ($RenderTo) {
    $win.Add_ContentRendered({
        if ($RenderPage -eq 'settings') {
            Open-Settings
            if ($RenderPreset) { Invoke-Preset $RenderPreset }
            if ($RenderSearch) { $ui.SearchBox.Text = $RenderSearch }
            elseif ($RenderPage -and $Categories -contains $env:TALON_RENDER_CAT) {
                $ui.NavList.SelectedItem = $ui.NavList.Items | Where-Object Tag -eq $env:TALON_RENDER_CAT | Select-Object -First 1
            }
        }
        $script:shot = New-Object Windows.Threading.DispatcherTimer
        $script:shot.Interval = [TimeSpan]::FromSeconds(4)
        $script:shot.Add_Tick({
            $script:shot.Stop()
            $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap 960, 600, 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
            $bmp.Render($win.Content)
            $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
            $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
            $fs = [IO.File]::Create($RenderTo); $enc.Save($fs); $fs.Close()
            $win.Close()
        })
        $script:shot.Start()
    })
}

try {
    [void]$win.ShowDialog()
} catch {
    "$(Get-Date -Format s) $($_ | Out-String)$($_.ScriptStackTrace)" | Add-Content (Join-Path $PSScriptRoot 'TalonLauncher.log')
    if ($RenderTo) { [Environment]::Exit(1) }
    [System.Windows.MessageBox]::Show("TalonLauncher hit an error:`n$($_.Exception.Message)", 'TalonLauncher', 'OK', 'Error') | Out-Null
}
if ($script:job) { try { $script:job.PS.Stop() } catch {} }
[Environment]::Exit(0)
