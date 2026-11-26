package service;

public class usuarioCreado {

    public static void main(String[] args) {
        UsuarioService servicio = new UsuarioService();

        try {
            boolean creado = servicio.registrarNuevoUsuario(
                    "gerente", "gerente123", "Gerente", "GERENTE"
            );

            if (creado) {
                System.out.println("Usuario gerente creado correctamente.");
            } else {
                System.err.println("No se pudo guardar el usuario.");
            }
        } catch (IllegalArgumentException ex) {
            System.err.println(ex.getMessage());
        } catch (ExcepcionPersistencia ex) {
            ex.printStackTrace();
        }
    }
}