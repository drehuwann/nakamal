<?php
// web/src/login.php
declare(strict_types=1);

// Entry point for sign-in and registration. Both forms POST here.
require_once __DIR__ . '/classes/csrf.php';
require_once __DIR__ . '/classes/auth.php';
require_once __DIR__ . '/classes/pdoUserRepository.php';
require_once __DIR__ . '/classes/menuBar.php';

session_start(); // cookie flags come from hardening.ini

function connectDatabase(): PDO {
    // Connection settings come from the environment defined in compose.yaml.
    $dsn = sprintf('mysql:host=%s;dbname=%s;charset=utf8mb4', getenv('DB_HOST'), getenv('DB_NAME'));

    return new PDO($dsn, getenv('DB_USER'), getenv('DB_PASSWORD'), [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_EMULATE_PREPARES => false,
    ]);
}

$errors = [];
$signupFailed = false;
$oldEmail = '';
$notice = isset($_GET['registered']) ? 'Compte créé. Vous pouvez vous connecter.' : null;

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $action = $_POST['action'] ?? '';
    $isSignup = $action === 'signup';

    if (!Csrf::isValid($_POST['csrf_token'] ?? null)) {
        http_response_code(403);
        $errors[] = 'Session expirée. Veuillez recommencer.';
    } elseif ($action !== 'signin' && !$isSignup) {
        $errors[] = 'Action inconnue.';
    } else {
        $email = Auth::normalizeEmail((string) ($_POST['email'] ?? ''));
        $password = (string) ($_POST['password'] ?? '');
        $oldEmail = $email;

        $errors = Auth::validate($email, $password, $isSignup);
        $signupFailed = $isSignup && $errors !== [];

        if ($errors === []) {
            try {
                $repo = new PdoUserRepository(connectDatabase());

                if ($isSignup) {
                    $userId = $repo->create($email, Auth::hash($password));
                    if ($userId === null) {
                        $errors[] = 'Un compte existe déjà avec cette adresse e-mail.';
                        $signupFailed = true;
                    } else {
                        // Post/redirect/get: a refresh does not resubmit the form.
                        header('Location: login.php?registered=1', true, 303);
                        exit;
                    }
                } else {
                    $user = $repo->findByEmail($email);

                    if (Auth::verify($password, $user['password_hash'] ?? null)) {
                        session_regenerate_id(true);
                        Csrf::rotate();
                        $_SESSION['user_id'] = $user['id'];
                        header('Location: index.php', true, 303);
                        exit;
                    }

                    $errors[] = 'E-mail ou mot de passe incorrect.';
                }
            } catch (PDOException $e) {
                error_log('login: database error: ' . $e->getMessage());
                $errors[] = 'Service temporairement indisponible.';
            }
        }
    }
}

$csrf = Csrf::token();
?>
<!DOCTYPE html>
<html lang="fr">
<?php
    $pageTitle = 'nakamals.nc - Connexion';
    require_once __DIR__ . '/includes/head.php';
?>
<body>

<?php
    require_once __DIR__ . '/classes/menuBar.php';
    echo (new MenuBar())->render();
?>
  <h1>Connexion</h1>

  <?php if ($notice !== null): ?>
    <p role="status"><?= htmlspecialchars($notice, ENT_QUOTES, 'UTF-8') ?></p>
  <?php endif; ?>

  <?php if (!$signupFailed): ?>
    <?php foreach ($errors as $error): ?>
      <p role="alert"><?= htmlspecialchars($error, ENT_QUOTES, 'UTF-8') ?></p>
    <?php endforeach; ?>
  <?php endif; ?>

  <form method="post" action="login.php">
    <input type="hidden" name="action" value="signin">
    <input type="hidden" name="csrf_token" value="<?= htmlspecialchars($csrf, ENT_QUOTES, 'UTF-8') ?>">
    <label for="signin-email">Adresse e-mail</label>
    <input id="signin-email" type="email" name="email" autocomplete="email" required>
    <label for="signin-password">Mot de passe</label>
    <input id="signin-password" type="password" name="password" autocomplete="current-password" required>
    <button type="submit">Se connecter</button>
  </form>

  <details<?= $signupFailed ? ' open' : '' ?>>
    <summary>Créer un compte</summary>
    <?php if ($signupFailed): ?>
      <?php foreach ($errors as $error): ?>
        <p role="alert"><?= htmlspecialchars($error, ENT_QUOTES, 'UTF-8') ?></p>
      <?php endforeach; ?>
    <?php endif; ?>
    <form method="post" action="login.php">
      <input type="hidden" name="action" value="signup">
      <input type="hidden" name="csrf_token" value="<?= htmlspecialchars($csrf, ENT_QUOTES, 'UTF-8') ?>">
      <label for="signup-email">Adresse e-mail</label>
      <input id="signup-email" type="email" name="email" value="<?= htmlspecialchars($signupFailed ? $oldEmail : '', ENT_QUOTES, 'UTF-8') ?>" autocomplete="email" required>
      <label for="signup-password">Mot de passe (12 caractères minimum)</label>
      <input id="signup-password" type="password" name="password" minlength="12" autocomplete="new-password" required>
      <button type="submit">Créer mon compte</button>
    </form>
  </details>
  <footer class="site-footer">
    <p>nakamals.nc — Un projet communautaire.</p>
  </footer>
</body>
</html>
