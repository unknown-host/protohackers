defmodule EchoServerTest do
  use ExUnit.Case

  describe "listen/1" do
    test "opens a listening socket" do
      assert {:ok, listener} = EchoServer.listen(port: 0)
      on_exit(fn -> :gen_tcp.close(listener) end)

      assert {:ok, port} = EchoServer.port(listener)
      assert port > 0
    end
  end

  describe "accept/1" do
    test "accepts an incoming connection" do
      {:ok, listener} = EchoServer.listen(port: 0)
      on_exit(fn -> :gen_tcp.close(listener) end)

      {:ok, port} = EchoServer.port(listener)

      # Start a client connection in another process.
      client_task =
        Task.async(fn ->
          :gen_tcp.connect(~c"localhost", port, [:binary, active: false])
        end)

      # Accept the incoming connection.
      assert {:ok, server_socket} = EchoServer.accept(listener)
      on_exit(fn -> :gen_tcp.close(server_socket) end)

      assert {:ok, client_socket} = Task.await(client_task)
      on_exit(fn -> :gen_tcp.close(client_socket) end)
    end
  end

  describe "echo/1" do
    test "echoes received binary data" do
      {:ok, listener} = EchoServer.listen(port: 0)
      on_exit(fn -> :gen_tcp.close(listener) end)

      {:ok, port} = EchoServer.port(listener)

      server_task =
        Task.async(fn ->
          {:ok, server_socket} = EchoServer.accept(listener)

          try do
            EchoServer.echo(server_socket)
          after
            :gen_tcp.close(server_socket)
          end
        end)

      {:ok, client_socket} =
        :gen_tcp.connect(~c"localhost", port, [:binary, active: false])

      on_exit(fn -> :gen_tcp.close(client_socket) end)

      data = <<0, 1, 2, 3, "hello", 255>>

      assert :ok = :gen_tcp.send(client_socket, data)
      assert :ok = :gen_tcp.shutdown(client_socket, :write)

      assert {:ok, ^data} =
               :gen_tcp.recv(client_socket, byte_size(data))

      assert {:error, :closed} = Task.await(server_task)
    end
  end

  test "handles 5 simultaneous clients" do
    {:ok, listener} = EchoServer.listen(port: 0)
    {:ok, port} = EchoServer.port(listener)

    server_pid =
      spawn(fn ->
        EchoServer.serve(listener)
      end)

    on_exit(fn ->
      Process.exit(server_pid, :kill)
      :gen_tcp.close(listener)
    end)

    clients =
      for _ <- 1..5 do
        {:ok, socket} =
          :gen_tcp.connect(~c"localhost", port, [:binary, active: false])

        socket
      end

    messages = Enum.map(1..5, &"hello #{&1}")

    # All clients do send data
    Enum.zip(clients, messages)
    |> Enum.each(fn {socket, message} ->
      :ok = :gen_tcp.send(socket, message)
    end)

    # Receiving all bytes back
    Enum.zip(clients, messages)
    |> Enum.each(fn {socket, message} ->
      assert {:ok, received} =
               :gen_tcp.recv(socket, byte_size(message), 1_000)

      assert received == message
    end)

    Enum.each(clients, &:gen_tcp.close/1)
  end
end
