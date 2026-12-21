<?php
// login.php: combined sign-in and registration page.
// Form processing is not implemented yet.

declare(strict_types=1);

header('Content-Type: text/html; charset=utf-8');

$pageTitle = 'Connexion - nakamals.nc';

// The signup block stays collapsed by default. It is only expanded when a
// signup POST is re-rendered with errors (future form processing).
$signupOpen = (($_SERVER['REQUEST_METHOD'] ?? '') === 'POST')
    && (($_POST['action'] ?? '') === 'signup');
?>
<!DOCTYPE html>
<html lang="fr">
<?php require_once __DIR__ . '/includes/head.php'; ?>
<body>

<?php
    require_once __DIR__ . '/classes/menuBar.php';
    echo (new MenuBar())->render();
?>

<main class="auth">
    <section class="auth-panel" id="login" aria-labelledby="connexion-title">
        <h1 id="connexion-title">Connexion</h1>
        <form method="post" action="login.php" class="auth-form">
            <input type="hidden" name="action" value="login">
            <label for="login-email">Adresse e-mail</label>
            <input id="login-email" name="email" type="email"
                   autocomplete="email" required>
            <label for="login-password">Mot de passe</label>
            <input id="login-password" name="password" type="password"
                   autocomplete="current-password" required>
            <button type="submit">Se connecter</button>
        </form>
    </section>

    <details class="auth-signup" <?= $signupOpen ? 'open' : '' ?>>
        <summary>Pas encore de compte ?</summary>

        <section class="auth-panel" id="signup" aria-labelledby="inscription-title">
            <h2 id="inscription-title">Inscription</h2>
            <form method="post" action="login.php" class="auth-form">
                <input type="hidden" name="action" value="signup">
                <label for="signup-pseudo">Pseudo</label>
                <input id="signup-pseudo" name="pseudo" type="text"
                       autocomplete="username" maxlength="50" required>
                <label for="signup-email">Adresse e-mail</label>
                <input id="signup-email" name="email" type="email"
                       autocomplete="email" required>
                <label for="signup-password">Mot de passe (12 caractères minimum)</label>
                <input id="signup-password" name="password" type="password"
                       autocomplete="new-password" minlength="12" required>
                <button type="submit">Créer mon compte</button>
            </form>
        </section>
    </details>
</main>

<footer class="site-footer">
    <p>nakamals.nc — Un projet communautaire.</p>
</footer>

</body>
</html>
