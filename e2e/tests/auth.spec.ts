import { test, expect } from '@playwright/test';

test.describe('Autentikasi pengguna (cloudscribe)', () => {
  test('halaman login tampil dengan field lengkap', async ({ page }) => {
    await page.goto('/Account/Login');
    await expect(page.locator('#UserName')).toBeVisible();
    await expect(page.locator('#Password')).toBeVisible();
    await expect(page.locator('#login-form button[type="submit"]')).toHaveText(/Log In/);
  });

  test('login dengan kredensial salah menampilkan error', async ({ page }) => {
    await page.goto('/Account/Login');
    await page.locator('#UserName').fill('user-tidak-ada');
    await page.locator('#Password').fill('salah-banget-123');
    await page.locator('#login-form button[type="submit"]').click();
    await expect(page).toHaveURL(/Account\/Login/i);
    await expect(page.locator('.validation-summary-errors, .text-danger, .alert').first()).toBeVisible();
  });

  test('form registrasi memvalidasi password minimal 8 karakter', async ({ page }) => {
    await page.goto('/Account/Register');
    await page.locator('#Username').fill('uji_user');
    await page.locator('#Email').fill('uji@example.com');
    await page.locator('#Password').fill('123');
    await page.locator('#ConfirmPassword').fill('123');
    await page.locator('button[type="submit"]', { hasText: 'Register' }).click();
    await expect(page.locator('.field-validation-error, .text-danger').filter({ hasText: /8 characters|at least 8/i }).first()).toBeVisible();
  });

  test('halaman register tampil dengan field lengkap', async ({ page }) => {
    await page.goto('/Account/Register');
    for (const id of ['#Username', '#Email', '#Password', '#ConfirmPassword']) {
      await expect(page.locator(id)).toBeVisible();
    }
  });
});
